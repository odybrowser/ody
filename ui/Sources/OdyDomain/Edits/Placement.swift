import OdyIdentity

extension ContextRecords {
    func checkContainer(_ key: ContainerKey) throws(EditRejection) {
        guard let space = spaces[key.space] else { throw EditRejection(.targetUnavailable, "\(key)") }
        if let window = key.window, !windows.contains(window) { throw EditRejection(.targetUnavailable, "\(key)") }
        if let owner = space.owningWindow, key.window != owner { throw EditRejection(.scope, "\(key)") }
        if let own = key.window.flatMap({ ownSpace(of: $0) }), own != key.space {
            throw EditRejection(.scope, "\(key)")
        }
    }

    func checkTarget(_ parent: ParentID) throws(EditRejection) -> ContainerKey {
        switch parent {
        case .container(let key):
            try checkContainer(key)
            return key
        case .folder(let id):
            guard folders[id] != nil, let root = root(of: parent) else {
                throw EditRejection(.targetUnavailable, "\(parent)")
            }
            return root
        }
    }

    func isManaged(_ parent: ParentID) -> Bool { parent.folder.flatMap { folders[$0] }?.isManaged ?? false }

    func checkPlacement(ofFolderDepth depth: Int, into parent: ParentID) throws(EditRejection) {
        guard case .pinned = try checkTarget(parent) else { throw EditRejection(.memberKind, "\(parent)") }
        guard !isManaged(parent) else { throw EditRejection(.managedFolder, "\(parent)") }
        guard folderPath(from: parent).count + depth <= Folder.depthLimit else {
            throw EditRejection(.folderDepth, "\(parent)")
        }
    }

    func checkPlacement(ofTabWithLiveLink live: Bool, into parent: ParentID) throws(EditRejection) {
        _ = try checkTarget(parent)
        guard live == isManaged(parent) else {
            throw EditRejection(live ? .managedTab : .managedFolder, "\(parent)")
        }
    }

    func checkFresh(_ tab: Tab) throws(EditRejection) {
        guard tabs[tab.id] == nil else { throw EditRejection(.identityInUse, "\(tab.id)") }
        guard (1...Tab.contentLimit).contains(tab.contents.count) else {
            throw EditRejection(.contentLimit, "\(tab.id)")
        }
        for content in tab.contents
        where tabByContent[content.id] != nil || archive[id: ArchiveEntryID(content.id.rawValue)] != nil {
            throw EditRejection(.identityInUse, "\(content.id)")
        }
    }
}
