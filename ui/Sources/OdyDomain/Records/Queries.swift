import OdyIdentity
import OrderedCollections

extension ContextRecords {
    package func items(in parent: ParentID) -> OrderedSet<ItemID> { membership[parent] ?? [] }

    package func parent(of item: ItemID) -> ParentID? { parentByItem[item] }

    package func owner(of content: ContentID) -> Tab? { tabByContent[content].flatMap { tabs[$0] } }

    package func content(_ id: ContentID) -> Content? { owner(of: id)?.contents[id: id] }

    package func exists(_ item: ItemID) -> Bool {
        switch item {
        case .tab(let id): tabs[id] != nil
        case .folder(let id): folders[id] != nil
        }
    }

    package func folderPath(from parent: ParentID) -> [FolderID] {
        var path: [FolderID] = []
        var current: ParentID? = parent
        while case .folder(let id) = current, !path.contains(id) {
            path.append(id)
            current = parentByItem[.folder(id)]
        }
        return path
    }

    package func root(of parent: ParentID) -> ContainerKey? {
        var seen: Set<FolderID> = []
        var current: ParentID? = parent
        while let step = current {
            switch step {
            case .container(let key): return key
            case .folder(let id):
                guard seen.insert(id).inserted else { return nil }
                current = parentByItem[.folder(id)]
            }
        }
        return nil
    }

    package func root(of item: ItemID) -> ContainerKey? { parentByItem[item].flatMap { root(of: $0) } }

    package func keepsAddress(_ tab: TabID) -> Bool { root(of: .tab(tab))?.keepsAddress ?? false }

    package func subtreeDepth(of item: ItemID) -> Int {
        guard case .folder(let id) = item else { return 0 }
        return 1 + (items(in: .folder(id)).map { subtreeDepth(of: $0) }.max() ?? 0)
    }

    package func descendants(of parent: ParentID) -> [ItemID] {
        items(in: parent).flatMap { item in
            [item] + (item.folder.map { descendants(of: .folder($0)) } ?? [])
        }
    }

    package func tabs(under parent: ParentID) -> [TabID] { descendants(of: parent).compactMap(\.tab) }

    package func topLevel(_ items: [ItemID]) -> [ItemID] {
        let chosen = Set(items)
        var seen: Set<ItemID> = []
        return items.filter { item in
            guard seen.insert(item).inserted, let parent = parentByItem[item] else { return false }
            return !folderPath(from: parent).contains { chosen.contains(.folder($0)) }
        }
    }

    package func ownSpace(of window: WindowID) -> SpaceID? {
        spaces.values.first { $0.owningWindow == window }?.id
    }

    package func isShown(_ key: ContainerKey, in window: WindowID) -> Bool {
        guard windows.contains(window), let space = spaces[key.space], key.window ?? window == window else {
            return false
        }
        return ownSpace(of: window).map { $0 == space.id } ?? space.isShared
    }

    package func isShown(_ item: ItemID, in window: WindowID) -> Bool {
        root(of: item).map { isShown($0, in: window) } ?? false
    }

    package func archiveOrigin(of space: SpaceID) -> ArchiveRecord.Origin? {
        switch spaces[space]?.scope {
        case .shared: .space(space)
        case .window(_, .standalone): .standalone
        case .window(_, .little): .little
        case .window(_, .incognito), nil: nil
        }
    }
}
