import Foundation
import OdyIdentity

extension ContextRecords {
    mutating func join(
        _ sourceID: TabID, into targetID: TabID, at index: Int?, orientation: TabLayout.Orientation?
    ) throws(EditRejection) {
        guard sourceID != targetID else { throw EditRejection(.sameTab, "\(sourceID)") }
        let source = try require(tab: sourceID)
        var target = try require(tab: targetID)
        guard source.liveLink == nil, target.liveLink == nil else {
            throw EditRejection(.managedTab, "\(source.liveLink == nil ? targetID : sourceID)")
        }
        guard source.contents.count + target.contents.count <= Tab.contentLimit else {
            throw EditRejection(.contentLimit, "\(targetID)")
        }
        let start = min(max(index ?? target.contents.count, 0), target.contents.count)
        for (offset, content) in source.contents.enumerated() { target.contents.insert(content, at: start + offset) }
        target.layout = TabLayout(orientation: target.layout?.orientation ?? orientation ?? .horizontal)
        detach(.tab(sourceID))
        tabs[sourceID] = nil
        store(target)
    }

    mutating func separate(_ contentID: ContentID, into newID: TabID) throws(EditRejection) {
        var owner = try requireOwner(of: contentID)
        guard owner.isSplit, let content = owner.contents[id: contentID] else {
            throw EditRejection(.lastContent, "\(contentID)")
        }
        guard tabs[newID] == nil else { throw EditRejection(.identityInUse, "\(newID)") }
        let place = try requirePlace(of: .tab(owner.id))
        owner.contents.remove(id: contentID)
        owner.settleLayout()
        store(owner)
        store(Tab(id: newID, contents: [content], viewedAt: owner.viewedAt))
        attach([.tab(newID)], to: place.parent, at: place.index + 1)
    }

    mutating func moveContent(_ contentID: ContentID, to index: Int) throws(EditRejection) {
        var owner = try requireOwner(of: contentID)
        guard let content = owner.contents.remove(id: contentID) else {
            throw EditRejection(.unknownRecord, "\(contentID)")
        }
        owner.contents.insert(content, at: min(max(index, 0), owner.contents.count))
        tabs[owner.id] = owner
    }

    mutating func removeContent(_ contentID: ContentID) throws(EditRejection) {
        var owner = try requireOwner(of: contentID)
        guard owner.isSplit else { throw EditRejection(.lastContent, "\(contentID)") }
        owner.contents.remove(id: contentID)
        owner.settleLayout()
        tabByContent[contentID] = nil
        tabs[owner.id] = owner
    }

    mutating func setLayout(_ layout: TabLayout, of id: TabID) throws(EditRejection) {
        var tab = try require(tab: id)
        let shares = layout.proportions
        guard tab.isSplit, shares.keys.allSatisfy({ tab.contents[id: $0] != nil }),
            shares.values.allSatisfy({ $0 > 0 }), shares.values.reduce(0, +) <= 1.0001
        else { throw EditRejection(.layout, "\(id)") }
        tab.layout = layout
        tabs[id] = tab
    }

    mutating func replaceShared(
        _ id: TabID, with replacement: Tab, movingTo key: ContainerKey, at index: Int?
    ) throws(EditRejection) {
        let original = try require(tab: id)
        guard keepsAddress(id), original.liveLink == nil, replacement.liveLink == nil else {
            throw EditRejection(.notShared, "\(id)")
        }
        guard key.window != nil else { throw EditRejection(.memberKind, "\(key)") }
        try checkContainer(key)
        try checkFresh(replacement)
        let place = try requirePlace(of: .tab(id))
        detach(.tab(id))
        store(replacement)
        attach([.tab(replacement.id)], to: place.parent, at: place.index)
        attach([.tab(id)], to: .container(key), at: index)
    }

    mutating func reportPage(_ id: ContentID, title: String?, address: URL?) throws(EditRejection) {
        let keeps = keepsAddress(try requireOwner(of: id).id)
        try update(content: id) { content in
            if let title, !title.isEmpty, !keeps || content.isAt(address) { content.title = title }
            if let address, !keeps { content.address = address }
        }
    }

    mutating func setChoices(_ choices: ManagedFolderChoices?, of id: FolderID) throws(EditRejection) {
        guard let folder = folders[id] else { throw EditRejection(.unknownRecord, "\(id)") }
        guard folder.isManaged || choices == nil else { throw EditRejection(.memberKind, "\(id)") }
        try update(folder: id) { $0.choices = choices.flatMap { $0.isEmpty ? nil : $0 } }
    }

    mutating func renameFolder(_ id: FolderID, to title: String) throws(EditRejection) {
        try update(folder: id) { folder in
            if let title = Self.trimmed(title) {
                folder.title = title
            } else if folder.title.isEmpty {
                folder.title = "Untitled"
            }
        }
    }
}
