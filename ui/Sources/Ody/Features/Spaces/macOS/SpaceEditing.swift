import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyProfiles

@MainActor
final class SpaceRemovals {
    var pending: Set<SpaceID> = []
}

@MainActor
final class SpaceEditing {
    unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    var undo: any UndoRegistering { scope.features.undo }

    func roots(of space: SpaceID, in store: TabStore) -> [ContainerKey] {
        [.favorites(space), .pinned(space)] + store.records.windows.map { .ordinary(space, $0) }
    }

    func tabs(of space: SpaceID, in store: TabStore) -> [TabID] {
        roots(of: space, in: store).flatMap { store.records.tabs(under: .container($0)) }
    }

    func contents(of tabs: [TabID], in store: TabStore) -> [ContentID] {
        tabs.flatMap { store.tab($0)?.contents.ids.elements ?? [] }
    }

    func planting(under parent: ParentID, in store: TabStore) -> [TabEdit] {
        store.items(in: parent).enumerated().flatMap { index, item -> [TabEdit] in
            switch item {
            case .tab(let id): store.records.closedTab(id).map { [.reopen($0, fallback: $0.root)] } ?? []
            case .folder(let id):
                store.folder(id).map {
                    [.insertFolder($0, into: parent, at: index)] + planting(under: .folder(id), in: store)
                } ?? []
            }
        }
    }

    func askNewProfile(selecting: Bool) {
        guard let window = scope.window else { return }
        let app = scope.app
        DialogSheet.present(on: window) { [weak scope] dismiss in
            CreateProfileDialog(
                behavior: .createOnly, existingProfileNames: Set(app.profiles.map(\.name)), spaces: [], checked: []
            ) { name, _ in
                dismiss()
                Task {
                    guard let profile = await app.createProfile(named: name) else {
                        scope?.window?.presentError(ImportError.profile)
                        return
                    }
                    if selecting { scope?.features.spaces.updateCreation { $0.profile = profile } }
                    if !selecting { SettingsWindowController.bringForwardIfOpen() }
                }
            } cancel: {
                dismiss()
                if !selecting { SettingsWindowController.bringForwardIfOpen() }
            }
        }
    }

    func canDelete(_ space: SpaceID) -> Bool {
        let pending = scope.app.spaceRemoval.pending
        guard scope.records.store(owning: space)?.space(space)?.isShared == true, !pending.contains(space) else {
            return false
        }
        return scope.app.stores.directory.references.contains { $0.space != space && !pending.contains($0.space) }
    }

    func confirmDeletion(of space: SpaceID) {
        guard canDelete(space), let store = scope.records.store(owning: space), let record = store.space(space)
        else { return }
        SpaceDeletion.confirm(
            named: record.name, asking: !tabs(of: space, in: store).isEmpty, on: scope.window
        ) { [weak self] in self?.delete(space) }
    }

    func delete(_ space: SpaceID) {
        let app = scope.app
        guard canDelete(space), let store = scope.records.store(owning: space),
            app.stores.rejection(ofRemoving: space, after: archiving(space, in: store)) == nil
        else { return }
        let contents = contents(of: tabs(of: space, in: store), in: store)
        for window in app.windows.all { window.peeks.drop(over: contents) }
        let live = contents.filter { content in app.windows.all.contains { $0.pages.contents[content] != nil } }
        guard !live.isEmpty else { return remove(space, from: store) }
        app.spaceRemoval.pending.insert(space)
        app.runtime.close(live, in: store.context) { [weak self] result in
            app.spaceRemoval.pending.remove(space)
            guard result.kept.isEmpty, result.busy.isEmpty else { return }
            self?.remove(space, from: store)
        }
    }

    private func archiving(_ space: SpaceID, in store: TabStore) -> [TabEdit] {
        [.archive(tabs(of: space, in: store), .manual, at: .now)]
    }

    private func remove(_ space: SpaceID, from store: TabStore) {
        let stores = scope.app.stores
        let references = stores.directory.references
        guard let record = store.space(space), record.isShared,
            let index = references.firstIndex(where: { $0.space == space }),
            let neighbour = (references[..<index].last ?? references[(index + 1)...].first)?.space
        else { return }
        let planted = Dictionary(
            uniqueKeysWithValues: roots(of: space, in: store).map {
                ($0, planting(under: .container($0), in: store))
            })
        let archive = archiving(space, in: store)
        guard stores.rejection(ofRemoving: space, after: archive) == nil else { return }
        for window in scope.app.windows.all where window.selection.shownSpace == space {
            window.switching.selectSpace(neighbour)
        }
        guard (try? stores.removeSpace(space, after: archive)) != nil else { return }
        let context = store.context
        undo.register(UndoStrings.deleteSpace, id: UUID()) { [weak self] in
            self?.restore(record, at: index, in: context, planting: planted)
        }
        scope.features.toasts.present(.undo("Space deleted"), at: .window)
    }

    private func restore(
        _ record: Space, at index: Int, in context: ContextID, planting planted: [ContainerKey: [TabEdit]]
    ) {
        let stores = scope.app.stores
        guard let store = stores.store(context), store.space(record.id) == nil,
            (try? stores.addSpace(record, in: context, at: min(index, stores.directory.references.count))) != nil
        else { return }
        for (root, edits) in planted where root.window.map(store.records.windows.contains) ?? true {
            _ = try? store.commit(edits)
        }
        undo.register(UndoStrings.deleteSpace, id: UUID()) { [weak self] in self?.delete(record.id) }
    }
}
