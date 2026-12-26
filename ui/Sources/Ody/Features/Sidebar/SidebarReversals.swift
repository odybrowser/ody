import Foundation
import OdyDomain

@MainActor
package struct SidebarReversals {
    package let store: TabStore

    package init(store: TabStore) {
        self.store = store
    }

    package func parting(_ tabs: [TabID], rejoining rest: [TabEdit] = []) -> [TabEdit] {
        let records = tabs.compactMap(store.tab)
        let places = records.compactMap { place(of: .tab($0.id)) }
        let separations = records.compactMap { record in
            record.contents.first.map { TabEdit.separate($0.id, into: record.id) }
        }
        let names = records.flatMap { record in
            (record.customTitle.map { [TabEdit.renameTab(record.id, to: $0)] } ?? [])
                + (record.icon.map { [TabEdit.setTabIcon(record.id, to: $0)] } ?? [])
        }
        return separations + rest + [.restoreItems(places)] + names
    }

    package func layout(of tab: TabID) -> [TabEdit] {
        guard let record = store.tab(tab), record.isSplit, let layout = record.layout else { return [] }
        return [.setLayout(tab, layout)]
    }

    package func rejoining(_ content: ContentID, from tab: TabID) -> [TabEdit]? {
        guard let owner = store.owner(of: content), let record = store.tab(owner), record.isSplit,
            let index = record.contents.index(id: content)
        else { return nil }
        return [.join(tab, into: owner, at: index, orientation: record.layout?.orientation)] + layout(of: owner)
    }

    package func renaming(_ folder: FolderID) -> [TabEdit]? {
        guard let title = store.folder(folder)?.title, !title.isEmpty else { return nil }
        return [.renameFolder(folder, to: title)]
    }

    package func planting(_ folders: [FolderID]) -> [TabEdit]? {
        let places = store.records.topLevel(folders.map(ItemID.folder)).compactMap(place)
        var edits: [TabEdit] = []
        for place in places.sorted(by: { $0.index < $1.index }) {
            guard let folder = place.item.folder, let planted = planting(folder, at: place) else { return nil }
            edits += planted
        }
        return edits.isEmpty ? nil : edits
    }

    private func planting(_ folder: FolderID, at place: ItemPlace) -> [TabEdit]? {
        guard let record = store.folder(folder) else { return nil }
        var edits: [TabEdit] = [.insertFolder(record, into: place.parent, at: place.index)]
        for (index, member) in store.items(in: .folder(folder)).enumerated() {
            guard let nested = member.folder,
                let planted = planting(nested, at: ItemPlace(item: member, parent: .folder(folder), index: index))
            else { return nil }
            edits += planted
        }
        return edits
    }

    private func place(of item: ItemID) -> ItemPlace? {
        guard let parent = store.records.parent(of: item),
            let index = store.items(in: parent).firstIndex(of: item)
        else { return nil }
        return ItemPlace(item: item, parent: parent, index: index)
    }
}
