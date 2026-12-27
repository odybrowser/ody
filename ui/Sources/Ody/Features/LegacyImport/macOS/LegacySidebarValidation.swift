import Foundation

extension LegacySidebar {
    func validate() throws {
        func check(_ condition: Bool, _ message: @autoclosure () -> String) throws {
            if !condition { throw LegacyFileError.invalid(message()) }
        }
        try check(!profiles.isEmpty && !spaces.isEmpty, "no profiles or no spaces")
        var visited = Set<UUID>()
        func visit(_ id: UUID, parent: UUID?) throws {
            guard let item = tree[id] else { throw LegacyFileError.invalid("missing item \(id)") }
            try check(item.parentID == parent, "parent mismatch for \(id)")
            try check(visited.insert(id).inserted, "item \(id) reached twice")
            for child in item.childIDs { try visit(child, parent: id) }
        }
        for rootID in tree.rootIDs {
            try check(tree[rootID]?.container != nil, "root \(rootID) isn't a container")
            try visit(rootID, parent: nil)
        }
        try check(visited.count == tree.items.count, "unreachable items")
        for entry in archive { try check(tree[entry.id] == nil, "archived tab \(entry.id) is also in the tree") }
        for profile in profiles {
            try check(tree.rootIDs.contains(profile.favoritesRootID), "profile \(profile.id) has no favorites root")
            try check(tree[profile.favoritesRootID]?.container == .favorites, "bad favorites root for \(profile.id)")
        }
        for space in spaces {
            try check(space.pinnedRootID != nil, "space \(space.id) has no pinned root")
        }
        for space in allSpaces {
            try check(profile(space.profileID) != nil, "space \(space.id) has no profile")
            if let pinnedRootID = space.pinnedRootID {
                try check(tree.rootIDs.contains(pinnedRootID), "space \(space.id) has no pinned root")
                try check(tree[pinnedRootID]?.container == .pinned, "bad pinned root for \(space.id)")
            }
            try check(tree.rootIDs.contains(space.unpinnedRootID), "space \(space.id) has no unpinned root")
            try check(tree[space.unpinnedRootID]?.container == .unpinned, "bad unpinned root for \(space.id)")
        }
    }
}
