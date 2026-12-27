import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package struct SidebarReversals {
    package let store: TabStore

    package init(store: TabStore) {
        self.store = store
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
