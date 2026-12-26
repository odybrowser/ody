import Foundation

extension ContextRecords {
    mutating func insert(_ tab: Tab, into parent: ParentID, at index: Int?) throws(EditRejection) {
        try checkFresh(tab)
        try checkPlacement(ofTabWithLiveLink: tab.liveLink != nil, into: parent)
        store(tab)
        attach([.tab(tab.id)], to: parent, at: index)
    }

    mutating func insert(_ folder: Folder, into parent: ParentID, at index: Int?) throws(EditRejection) {
        guard folders[folder.id] == nil else { throw EditRejection(.identityInUse, "\(folder.id)") }
        try checkPlacement(ofFolderDepth: 1, into: parent)
        folders[folder.id] = folder
        membership[.folder(folder.id)] = []
        attach([.folder(folder.id)], to: parent, at: index)
    }

    mutating func move(_ items: [ItemID], to parent: ParentID, at index: Int?) throws(EditRejection) {
        for item in items where !exists(item) || parentByItem[item] == nil {
            throw EditRejection(.unknownRecord, "\(item)")
        }
        let moved = topLevel(items)
        let path = folderPath(from: parent)
        for item in moved {
            switch item {
            case .folder(let id):
                guard !path.contains(id) else { throw EditRejection(.cycle, "\(item)") }
                try checkPlacement(ofFolderDepth: subtreeDepth(of: item), into: parent)
            case .tab:
                try checkPlacement(ofTabWithLiveLink: false, into: parent)
            }
        }
        for item in moved {
            if let id = item.tab, parentByItem[item] != parent { tabs[id]?.liveLink = nil }
            detach(item)
        }
        attach(moved, to: parent, at: index)
    }

    mutating func restore(_ places: [ItemPlace]) throws(EditRejection) {
        for place in places where !exists(place.item) || parentByItem[place.item] == nil {
            throw EditRejection(.unknownRecord, "\(place.item)")
        }
        for place in places {
            switch place.item {
            case .folder(let id):
                guard !folderPath(from: place.parent).contains(id) else {
                    throw EditRejection(.cycle, "\(place.item)")
                }
                try checkPlacement(ofFolderDepth: subtreeDepth(of: place.item), into: place.parent)
            case .tab:
                try checkPlacement(ofTabWithLiveLink: place.link != nil, into: place.parent)
                if let link = place.link, lists(link, in: place.parent, besides: place.item) {
                    throw EditRejection(.changedSince, "link \(place.item)")
                }
            }
        }
        for place in places {
            if let id = place.item.tab, parentByItem[place.item] != place.parent { tabs[id]?.liveLink = place.link }
            detach(place.item)
        }
        for place in places.sorted(by: { $0.index < $1.index }) {
            attach([place.item], to: place.parent, at: place.index)
        }
    }

    private func lists(_ link: URL, in parent: ParentID, besides item: ItemID) -> Bool {
        items(in: parent).contains { $0 != item && $0.tab.flatMap { tabs[$0]?.liveLink } == link }
    }

    mutating func remove(_ items: [ItemID]) throws(EditRejection) {
        for item in items where !exists(item) { throw EditRejection(.unknownRecord, "\(item)") }
        for item in topLevel(items) {
            detach(item)
            discard(item)
        }
    }
}
