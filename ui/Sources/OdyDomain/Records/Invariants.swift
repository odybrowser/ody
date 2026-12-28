import OdyIdentity

extension ContextRecords {
    package func validate() throws(InvariantViolation) {
        guard try derivedParents() == parentByItem else { throw InvariantViolation(.parentIndex, "\(context)") }
        guard try derivedOwners() == tabByContent else { throw InvariantViolation(.ownerIndex, "\(context)") }
        try validateSpaces()
        var reached: Set<ItemID> = []
        for parent in membership.keys {
            guard case .container(let key) = parent else { continue }
            try validateRoot(key)
            try walk(parent, root: key, depth: 0, reached: &reached)
        }
        let records = tabs.keys.map(ItemID.tab) + folders.keys.map(ItemID.folder)
        if let lost = records.first(where: { !reached.contains($0) }) {
            throw InvariantViolation(.reachable, "\(lost)")
        }
        for case .folder(let id) in membership.keys where folders[id] == nil {
            throw InvariantViolation(.reachable, "\(id)")
        }
        for tab in tabs.values { try validate(tab) }
        if let entry = archive.first(where: { tabByContent[$0.content.id] != nil }) {
            throw InvariantViolation(.archivedActive, "\(entry.id)")
        }
    }

    private func validateSpaces() throws(InvariantViolation) {
        var owners: Set<WindowID> = []
        for space in spaces.values {
            let isIncognito = if case .window(_, .incognito) = space.scope { true } else { false }
            guard isIncognito == context.isPrivate else { throw InvariantViolation(.contextMode, "\(space.id)") }
            guard let window = space.owningWindow else { continue }
            guard windows.contains(window) else { throw InvariantViolation(.rootWindow, "\(space.id)") }
            guard owners.insert(window).inserted else { throw InvariantViolation(.oneOwnSpace, "\(window)") }
        }
        if context.isPrivate, !archive.isEmpty { throw InvariantViolation(.contextMode, "archive") }
        if context.isPrivate, !transfers.isEmpty { throw InvariantViolation(.contextMode, "transfers") }
        for transfer in transfers.values where transfer.role == .destination && transfer.phase == .staged {
            let hidden = transfer.tab
            guard tabs[hidden.id] == nil, hidden.contents.allSatisfy({ tabByContent[$0.id] == nil }) else {
                throw InvariantViolation(.transfer, "\(transfer.id)")
            }
        }
    }

    private func validateRoot(_ key: ContainerKey) throws(InvariantViolation) {
        guard let space = spaces[key.space] else { throw InvariantViolation(.rootSpace, "\(key)") }
        if let window = key.window, !windows.contains(window) { throw InvariantViolation(.rootWindow, "\(key)") }
        if let owner = space.owningWindow, key.window != owner { throw InvariantViolation(.rootScope, "\(key)") }
        if let own = key.window.flatMap({ ownSpace(of: $0) }), own != key.space {
            throw InvariantViolation(.rootScope, "\(key)")
        }
    }

    private func walk(
        _ parent: ParentID, root: ContainerKey, depth: Int, reached: inout Set<ItemID>
    ) throws(InvariantViolation) {
        let managed = parent.folder.flatMap { folders[$0] }?.isManaged ?? false
        for item in items(in: parent) {
            guard reached.insert(item).inserted else { throw InvariantViolation(.oneParent, "\(item)") }
            switch item {
            case .tab(let id):
                guard let tab = tabs[id] else { throw InvariantViolation(.reachable, "\(item)") }
                guard (tab.liveLink != nil) == managed else { throw InvariantViolation(.managedFolder, "\(item)") }
            case .folder(let id):
                guard folders[id] != nil else { throw InvariantViolation(.reachable, "\(item)") }
                guard case .pinned = root, !managed else { throw InvariantViolation(.memberKind, "\(item)") }
                guard depth < Folder.depthLimit else { throw InvariantViolation(.folderDepth, "\(item)") }
                try walk(.folder(id), root: root, depth: depth + 1, reached: &reached)
            }
        }
    }

    private func validate(_ tab: Tab) throws(InvariantViolation) {
        guard (1...Tab.contentLimit).contains(tab.contents.count) else {
            throw InvariantViolation(.contentCount, "\(tab.id)")
        }
        guard let layout = tab.layout else {
            if tab.isSplit { throw InvariantViolation(.layout, "\(tab.id)") }
            return
        }
        let proportions = layout.proportions
        guard tab.isSplit, proportions.keys.allSatisfy({ tab.contents[id: $0] != nil }),
            proportions.values.allSatisfy({ $0 > 0 }), proportions.values.reduce(0, +) <= 1.0001
        else { throw InvariantViolation(.layout, "\(tab.id)") }
    }
}
