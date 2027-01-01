import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

extension FolderEditing {
    func confirmDeletion(of folders: [FolderID]) {
        let top = folders.filter { folder in !records.folderPath(of: .folder(folder)).contains(where: folders.contains)
        }
        FolderDeletion.confirm(
            top.map(\.rawValue)[...],
            with: FolderDeletion.Host(
                window: { [weak self] in self?.window() },
                subject: { [weak self] id in
                    let folder = FolderID(id)
                    guard let self, let store = records.store(holding: ItemID.folder(folder)),
                        let record = store.folder(folder)
                    else { return nil }
                    return FolderDeletion.Subject(
                        title: record.title.isEmpty ? "Untitled" : record.title, icon: record.icon,
                        live: record.management,
                        isEmpty: store.items(in: .folder(folder)).isEmpty)
                },
                delete: { [weak self] in self?.delete(FolderID($0)) }))
    }

    func delete(_ folder: FolderID) {
        guard let store = records.store(holding: ItemID.folder(folder)) else { return }
        picks.clear()
        let contents = store.records.tabs(under: .folder(folder)).flatMap {
            store.tab($0)?.contents.ids.elements ?? []
        }
        guard !contents.isEmpty else {
            remove(folder, from: store)
            return toast(.undo("Folder deleted"), .window)
        }
        closing.closeTogether(contents.reversed(), named: UndoStrings.deleteFolder, announcing: false) {
            [weak self] _ in
            guard let self, store.records.tabs(under: .folder(folder)).isEmpty else { return }
            remove(folder, from: store)
        }
    }

    private func remove(_ folder: FolderID, from store: TabStore) {
        guard let planting = SidebarReversals(store: store).planting([folder]),
            (try? store.commit(.removeItems([.folder(folder)]))) != nil
        else { return }
        closing.undo.register(UndoStrings.deleteFolder, id: UUID()) { [weak self] in
            guard (try? store.commit(planting)) != nil else { return }
            self?.closing.undo.register(UndoStrings.deleteFolder, id: UUID()) { self?.delete(folder) }
        }
    }
}
