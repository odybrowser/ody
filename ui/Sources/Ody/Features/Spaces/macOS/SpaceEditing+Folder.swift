import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

extension SpaceEditing {
    func export(_ space: SpaceID, into destination: SpaceID) {
        let app = scope.app
        guard space != destination, let store = scope.records.store(owning: space),
            let record = store.space(space), record.isShared, store.space(destination)?.isShared == true,
            !app.spaceRemoval.pending.contains(space), !app.spaceRemoval.pending.contains(destination),
            let index = app.stores.directory.references.firstIndex(where: { $0.space == space })
        else { return }
        let focused = scope.selection.shownSpace == space ? scope.selection.current : nil
        let folder = Folder(id: FolderID(UUID()), title: record.name)
        let today = Folder(id: FolderID(UUID()), title: "Today")
        let own = ContainerKey.ordinary(space, scope.id)
        let kept = store.items(in: .container(.favorites(space))) + store.items(in: .container(.pinned(space)))
        let ordinary = Array(store.items(in: .container(own)))
        let places = roots(of: space, in: store).flatMap { root in
            store.items(in: .container(root)).enumerated().map {
                ItemPlace(item: $0.element, parent: .container(root), index: $0.offset)
            }
        }
        var edits: [TabEdit] = [
            .insertFolder(folder, into: .container(.pinned(destination)), at: 0),
            .moveItems(Array(kept), to: .folder(folder.id), at: nil),
        ]
        if !ordinary.isEmpty {
            edits += [
                .insertFolder(today, into: .folder(folder.id), at: nil),
                .moveItems(ordinary, to: .folder(today.id), at: nil),
            ]
        }
        for window in store.records.windows where window != scope.id {
            let items = Array(store.items(in: .container(.ordinary(space, window))))
            if !items.isEmpty { edits.append(.moveItems(items, to: .container(.ordinary(destination, window)), at: 0)) }
        }
        guard app.stores.rejection(ofRemoving: space, after: edits) == nil else { return }
        scope.picks.clear()
        for window in app.windows.all where window.selection.shownSpace == space {
            window.switching.selectSpace(destination)
        }
        guard (try? app.stores.removeSpace(space, after: edits)) != nil else { return }
        if let focused { scope.switching.select(focused) }
        let context = store.context
        let folders = [folder.id] + (ordinary.isEmpty ? [] : [today.id])
        undo.register(UndoStrings.turnIntoFolder, id: UUID()) { [weak self] in
            self?.unfold(record, at: index, in: context, places: places, folders: folders, destination: destination)
        }
        scope.features.toasts.present(.undo("Space turned into folder"), at: .window)
    }

    private func unfold(
        _ record: Space, at index: Int, in context: ContextID, places: [ItemPlace], folders: [FolderID],
        destination: SpaceID
    ) {
        let stores = scope.app.stores
        guard let store = stores.store(context), store.space(record.id) == nil, let folder = folders.first,
            store.folder(folder) != nil
        else { return }
        let surviving = places.filter { place in
            store.records.parent(of: place.item) != nil
                && (place.parent.container?.window.map(store.records.windows.contains) ?? true)
        }
        let emptied = folders.reversed().filter { store.folder($0) != nil }.map(ItemID.folder)
        let index = min(index, stores.directory.references.count)
        let edits: [TabEdit] = [.restoreItems(surviving), .removeItems(emptied)]
        guard (try? stores.addSpace(record, in: context, at: index, then: edits)) != nil else { return }
        undo.register(UndoStrings.turnIntoFolder, id: UUID()) { [weak self] in
            self?.export(record.id, into: destination)
        }
    }

    func turnIntoSpace(_ folder: FolderID) {
        let stores = scope.app.stores
        let source = scope.selection.shownSpace
        guard let store = scope.records.store(holding: ItemID.folder(folder)), let record = store.folder(folder),
            !record.isManaged
        else { return }
        let contents = contents(of: store.records.tabs(under: .folder(folder)), in: store)
        let focused = scope.selection.current.flatMap { contents.contains($0) ? $0 : nil }
        let space = Space(id: .fresh(), name: record.title, icon: nil, theme: nil)
        let moved = Array(store.items(in: .folder(folder)))
        let edits: [TabEdit] = [
            .moveItems(moved, to: .container(.pinned(space.id)), at: nil), .removeItems([.folder(folder)]),
        ]
        guard (try? stores.addSpace(space, in: store.context, then: edits)) != nil else { return }
        scope.usage.note(.spaceCreated(.folder))
        scope.picks.clear()
        if focused != nil { scope.selection.choose(nil, in: source) }
        scope.switching.selectSpace(space.id)
        if let focused { scope.switching.select(focused) }
    }
}
