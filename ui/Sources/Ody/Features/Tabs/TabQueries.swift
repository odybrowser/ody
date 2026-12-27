import OdyDomain
import OdyIdentity

extension TabStore {
    package func tab(_ id: TabID) -> Tab? { records.tabs[id] }

    package func folder(_ id: FolderID) -> Folder? { records.folders[id] }

    package func space(_ id: SpaceID) -> Space? { records.spaces[id] }

    package func owner(of content: ContentID) -> TabID? { records.tabByContent[content] }

    package func placement(of tab: TabID) -> ContainerKey? { records.root(of: .tab(tab)) }

    package func items(in parent: ParentID) -> [ItemID] { Array(records.items(in: parent)) }

    package func ordinaryList(of window: WindowID, showing space: SpaceID?) -> ContainerKey? {
        guard records.windows.contains(window) else { return nil }
        if let own = records.ownSpace(of: window) { return .ordinary(own, window) }
        guard let space, records.spaces[space]?.isShared == true else { return nil }
        return .ordinary(space, window)
    }

    package func canMove(_ items: [ItemID], to parent: ParentID) -> Bool {
        rejection(of: [.moveItems(items, to: parent, at: nil)]) == nil
    }

    package func canJoin(_ tab: TabID, into target: TabID) -> Bool {
        rejection(of: [.join(tab, into: target, at: nil, orientation: nil)]) == nil
    }
}
