import OdyIdentity

extension ContextRecords {
    func require(tab id: TabID) throws(EditRejection) -> Tab {
        guard let tab = tabs[id] else { throw EditRejection(.unknownRecord, "\(id)") }
        return tab
    }

    func requireOwner(of content: ContentID) throws(EditRejection) -> Tab {
        guard let tab = owner(of: content) else { throw EditRejection(.unknownRecord, "\(content)") }
        return tab
    }

    func requirePlace(of item: ItemID) throws(EditRejection) -> (parent: ParentID, index: Int) {
        guard let parent = parentByItem[item], let index = items(in: parent).firstIndex(of: item) else {
            throw EditRejection(.unknownRecord, "\(item)")
        }
        return (parent, index)
    }

    mutating func update(tab id: TabID, _ change: (inout Tab) -> Void) throws(EditRejection) {
        var tab = try require(tab: id)
        change(&tab)
        tabs[id] = tab
    }

    mutating func update(content id: ContentID, _ change: (inout Content) -> Void) throws(EditRejection) {
        var tab = try requireOwner(of: id)
        guard var content = tab.contents[id: id] else { throw EditRejection(.unknownRecord, "\(id)") }
        change(&content)
        tab.contents[id: id] = content
        tabs[tab.id] = tab
    }

    mutating func update(folder id: FolderID, _ change: (inout Folder) -> Void) throws(EditRejection) {
        guard var folder = folders[id] else { throw EditRejection(.unknownRecord, "\(id)") }
        change(&folder)
        folders[id] = folder
    }

    mutating func update(space id: SpaceID, _ change: (inout Space) -> Void) throws(EditRejection) {
        guard var space = spaces[id] else { throw EditRejection(.unknownRecord, "\(id)") }
        change(&space)
        spaces[id] = space
    }

    mutating func store(_ tab: Tab) {
        tabs[tab.id] = tab
        for content in tab.contents { tabByContent[content.id] = tab.id }
    }

    mutating func attach(_ items: [ItemID], to parent: ParentID, at index: Int?) {
        var siblings = membership[parent] ?? []
        var position = min(max(index ?? siblings.count, 0), siblings.count)
        for item in items {
            siblings.insert(item, at: position)
            parentByItem[item] = parent
            position += 1
        }
        membership[parent] = siblings
    }

    mutating func detach(_ item: ItemID) {
        guard let parent = parentByItem.removeValue(forKey: item) else { return }
        membership[parent]?.remove(item)
    }

    mutating func discard(_ item: ItemID) {
        switch item {
        case .tab(let id):
            for content in tabs.removeValue(forKey: id)?.contents ?? [] where tabByContent[content.id] == id {
                tabByContent[content.id] = nil
            }
        case .folder(let id):
            for child in membership.removeValue(forKey: .folder(id)) ?? [] {
                parentByItem[child] = nil
                discard(child)
            }
            folders[id] = nil
        }
    }

    mutating func file(_ record: ArchiveRecord) {
        archive.remove(id: record.id)
        archive.append(record)
    }
}
