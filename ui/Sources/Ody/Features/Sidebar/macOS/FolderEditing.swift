import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class FolderEditing {
    var toast: (ToastMessage, Toast.Location) -> Void = { _, _ in }
    var window: () -> NSWindow? = { nil }
    var leaveLibrary: () -> Void = {}
    var refresh: (FolderID, Bool) -> Void = { _, _ in }
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let picks: SidebarPicks
    let switching: TabSwitching
    let closing: TabClosing

    init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, picks: SidebarPicks,
        switching: TabSwitching, closing: TabClosing
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.picks = picks
        self.switching = switching
        self.closing = closing
    }

    @discardableResult
    func create(in space: SpaceID, title: String = "", startEditing: Bool = false) -> FolderID? {
        guard records.kind == .regular, let store = records.store(owning: space) else { return nil }
        if space != selection.shownSpace { switching.selectSpace(space) }
        let folder = Folder(id: FolderID(UUID()), title: title.trimmingCharacters(in: .whitespacesAndNewlines))
        guard (try? store.commit(.insertFolder(folder, into: .container(.pinned(space)), at: nil))) != nil else {
            return nil
        }
        created(folder.id, startEditing: startEditing)
        return folder.id
    }

    @discardableResult
    func createNested(in parent: FolderID) -> FolderID? {
        guard let store = records.store(holding: ItemID.folder(parent)),
            let space = records.space(of: ItemID.folder(parent))
        else { return nil }
        let folder = Folder(id: FolderID(UUID()))
        guard store.rejection(of: [.insertFolder(folder, into: .folder(parent), at: nil)]) == nil else { return nil }
        leaveLibrary()
        if space != selection.shownSpace { switching.selectSpace(space) }
        _ = try? store.commit(.insertFolder(folder, into: .folder(parent), at: nil))
        created(folder.id, startEditing: true)
        return folder.id
    }

    @discardableResult
    func wrap(_ items: [ItemID], title: String = "", startEditing: Bool = true) -> FolderID? {
        let space = selection.shownSpace
        guard records.kind == .regular, let store = records.store(owning: space) else { return nil }
        let top = store.records.topLevel(items)
        guard !top.isEmpty, top.allSatisfy({ store.records.root(of: $0)?.space == space }) else { return nil }
        let folder = Folder(id: FolderID(UUID()), title: title)
        let parents = Set(top.compactMap { store.records.parent(of: $0) })
        let moves = TabEdit.moveItems(top, to: .folder(folder.id), at: nil)
        let shared = parents.count == 1 ? parents.first : nil
        let candidates = [shared, .container(.pinned(space))].compactMap { $0 }
        for parent in candidates where parent.container?.window == nil {
            guard (try? store.commit([.insertFolder(folder, into: parent, at: nil), moves])) != nil else { continue }
            created(folder.id, startEditing: startEditing)
            return folder.id
        }
        return nil
    }

    func created(_ folder: FolderID, startEditing: Bool) {
        picks.clear()
        state.expandAncestors(of: .folder(folder))
        state.setExpanded(folder, true)
        if startEditing { state.editingFolder = folder }
    }

    func rename(_ folder: FolderID, to title: String) {
        _ = try? records.store(holding: ItemID.folder(folder))?.commit(.renameFolder(folder, to: title))
    }

    func setIcon(_ icon: String?, of folder: FolderID) {
        _ = try? records.store(holding: ItemID.folder(folder))?.commit(.setFolderIcon(folder, to: icon))
    }

    func duplicate(_ folder: FolderID) {
        guard let store = records.store(holding: ItemID.folder(folder)),
            let parent = store.records.parent(of: .folder(folder)),
            let index = store.items(in: parent).firstIndex(of: .folder(folder))
        else { return }
        _ = try? store.commit(copies(of: .folder(folder), in: store, into: parent, at: index + 1))
    }

    func managed(in space: SpaceID) -> FolderID? {
        guard let store = records.store(owning: space) else { return nil }
        return store.records.descendants(of: .container(.pinned(space))).compactMap(\.folder)
            .first { store.folder($0)?.isManaged == true }
    }

    func hasManaged(in space: SpaceID) -> Bool { managed(in: space) != nil }

    func toggleManaged(in space: SpaceID) {
        guard records.kind == .regular, let store = records.store(owning: space),
            store.space(space)?.isShared == true
        else { return }
        if let managed = managed(in: space) { return confirmDeletion(of: [managed]) }
        leaveLibrary()
        if space != selection.shownSpace { switching.selectSpace(space) }
        let folder = Folder(
            id: FolderID(UUID()), title: "Pull Requests", icon: "github", management: .gitHubPullRequests)
        guard (try? store.commit(.insertFolder(folder, into: .container(.pinned(space)), at: nil))) != nil else {
            return
        }
        created(folder.id, startEditing: false)
        state.revealManaged(folder.id, for: .seconds(LiveFolderReveal.duration))
        refresh(folder.id, true)
    }

    private func copies(of item: ItemID, in store: TabStore, into parent: ParentID, at index: Int?) -> [TabEdit] {
        switch item {
        case .tab(let id):
            guard let tab = store.tab(id) else { return [] }
            var copy = tab.recreated()
            copy.customTitle = tab.customTitle
            copy.icon = tab.icon
            copy.viewedAt = .now
            return [.insertTab(copy, into: parent, at: index)]
        case .folder(let id):
            guard let folder = store.folder(id) else { return [] }
            let copy = Folder(id: FolderID(UUID()), title: folder.title, icon: folder.icon)
            return [.insertFolder(copy, into: parent, at: index)]
                + store.items(in: .folder(id)).flatMap { copies(of: $0, in: store, into: .folder(copy.id), at: nil) }
        }
    }
}
