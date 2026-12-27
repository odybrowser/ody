import OdyIdentity

extension ContextRecords {
    mutating func add(_ space: Space) throws(EditRejection) {
        guard spaces[space.id] == nil else { throw EditRejection(.identityInUse, "\(space.id)") }
        let isIncognito = if case .window(_, .incognito) = space.scope { true } else { false }
        guard isIncognito == context.isPrivate else { throw EditRejection(.scope, "\(space.id)") }
        if let window = space.owningWindow {
            guard windows.contains(window) else { throw EditRejection(.targetUnavailable, "\(window)") }
            guard ownSpace(of: window) == nil else { throw EditRejection(.scope, "\(window)") }
        }
        spaces[space.id] = space
        guard space.isShared else { return }
        membership[.container(.favorites(space.id))] = []
        membership[.container(.pinned(space.id))] = []
    }

    mutating func removeSpace(_ id: SpaceID) throws(EditRejection) {
        guard spaces[id] != nil else { throw EditRejection(.unknownRecord, "\(id)") }
        if let move = pendingTransfers(naming: id).first { throw EditRejection(.transferPending, "\(move)") }
        spaces[id] = nil
        removeRoots { $0.space == id }
    }

    mutating func retire(_ window: WindowID) throws(EditRejection) {
        guard windows.remove(window) != nil else { throw EditRejection(.unknownRecord, "\(window)") }
        removeRoots { $0.window == window }
        spaces = spaces.filter { $0.value.owningWindow != window }
    }

    private mutating func removeRoots(where matches: (ContainerKey) -> Bool) {
        for case .container(let key) in Array(membership.keys) where matches(key) {
            for item in membership.removeValue(forKey: .container(key)) ?? [] {
                parentByItem[item] = nil
                discard(item)
            }
        }
    }
}
