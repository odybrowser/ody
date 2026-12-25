import OdyDomain

package struct WindowOutline: Equatable, Sendable, Codable {
    package struct Row: Equatable, Sendable, Codable {
        package let item: ItemID
        package let depth: Int
        package let parent: ParentID
    }

    package let space: SpaceID
    package let window: WindowID
    package let favorites: [TabID]
    package let pinned: [Row]
    package let ordinary: [TabID]

    package var parents: Set<ParentID> {
        let roots: [ContainerKey] = [.favorites(space), .pinned(space), .ordinary(space, window)]
        return Set(roots.map(ParentID.container) + pinned.compactMap { $0.item.folder.map(ParentID.folder) })
    }

    package func isAffected(by changes: RecordChanges) -> Bool {
        !parents.isDisjoint(with: changes.parents) || changes.removedSpaces.contains(space)
    }
}

extension TabStore {
    package func outline(of space: SpaceID, in window: WindowID) -> WindowOutline? {
        guard records.spaces[space] != nil, ordinaryList(of: window, showing: space)?.space == space else {
            return nil
        }
        return WindowOutline(
            space: space, window: window,
            favorites: records.items(in: .container(.favorites(space))).compactMap(\.tab),
            pinned: rows(in: .container(.pinned(space)), depth: 0),
            ordinary: records.items(in: .container(.ordinary(space, window))).compactMap(\.tab))
    }

    private func rows(in parent: ParentID, depth: Int) -> [WindowOutline.Row] {
        records.items(in: parent).flatMap { item in
            [WindowOutline.Row(item: item, depth: depth, parent: parent)]
                + (item.folder.map { rows(in: .folder($0), depth: depth + 1) } ?? [])
        }
    }
}
