import OdyIdentity

package struct ClosedTab: Hashable, Sendable, Codable {
    package let tab: Tab
    package let parent: ParentID
    package let root: ContainerKey
    package let index: Int
    package let siblings: [ItemID]

    package init(tab: Tab, parent: ParentID, root: ContainerKey, index: Int, siblings: [ItemID]) {
        self.tab = tab
        self.parent = parent
        self.root = root
        self.index = index
        self.siblings = siblings
    }
}

package struct ClosedContent: Hashable, Sendable, Codable {
    package let content: Content
    package let tab: TabID
    package let root: ContainerKey
    package let index: Int
    package let layout: TabLayout?
    package let detached: TabID

    package init(
        content: Content, tab: TabID, root: ContainerKey, index: Int, layout: TabLayout?, detached: TabID
    ) {
        self.content = content
        self.tab = tab
        self.root = root
        self.index = index
        self.layout = layout
        self.detached = detached
    }
}

extension ContextRecords {
    package func closedTab(_ id: TabID) -> ClosedTab? {
        guard let tab = tabs[id], let parent = parentByItem[.tab(id)], let root = root(of: parent) else {
            return nil
        }
        let siblings = items(in: parent)
        guard let index = siblings.firstIndex(of: .tab(id)) else { return nil }
        return ClosedTab(tab: tab, parent: parent, root: root, index: index, siblings: Array(siblings))
    }

    package func closedContent(_ id: ContentID, detachedAs detached: TabID) -> ClosedContent? {
        guard let tab = owner(of: id), let index = tab.contents.index(id: id), let content = tab.contents[id: id],
            let root = root(of: .tab(tab.id))
        else { return nil }
        return ClosedContent(
            content: content, tab: tab.id, root: root, index: index, layout: tab.layout, detached: detached)
    }
}
