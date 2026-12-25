package enum RecordMutation: Hashable, Sendable, Codable {
    case putSpace(Space)
    case putWindow(WindowID)
    case putFolder(Folder)
    case putTab(Tab)
    case putMembership(ParentID, [ItemID])
    case putArchive(ArchiveRecord)
    case deleteArchive(ArchiveEntryID)
    case deleteMembership(ParentID)
    case deleteTab(TabID)
    case deleteFolder(FolderID)
    case deleteWindow(WindowID)
    case deleteSpace(SpaceID)
}

package struct RecordChanges: Equatable, Sendable, Codable {
    package var parents: Set<ParentID> = []
    package var tabs: Set<TabID> = []
    package var contents: Set<ContentID> = []
    package var folders: Set<FolderID> = []
    package var spaces: Set<SpaceID> = []
    package var archive: Set<ArchiveEntryID> = []
    package var removedTabs: Set<TabID> = []
    package var removedContents: Set<ContentID> = []
    package var removedFolders: Set<FolderID> = []
    package var removedSpaces: Set<SpaceID> = []
    package var removedArchive: Set<ArchiveEntryID> = []
    package var mutations: [RecordMutation] = []

    package var isStructural: Bool {
        !parents.isEmpty || !removedTabs.isEmpty || !removedFolders.isEmpty || !removedSpaces.isEmpty
    }

    package var isEmpty: Bool { mutations.isEmpty }
}

extension RecordChanges {
    package init(from before: ContextRecords, to after: ContextRecords) {
        var puts: [RecordMutation] = []
        var deletes: [RecordMutation] = []
        spaces = Self.changed(before.spaces, after.spaces)
        removedSpaces = Self.removed(before.spaces, after.spaces)
        puts += Self.ordered(spaces).compactMap { after.spaces[$0].map(RecordMutation.putSpace) }
        puts += Self.ordered(after.windows.subtracting(before.windows)).map(RecordMutation.putWindow)
        folders = Self.changed(before.folders, after.folders)
        removedFolders = Self.removed(before.folders, after.folders)
        puts += Self.ordered(folders).compactMap { after.folders[$0].map(RecordMutation.putFolder) }
        tabs = Self.changed(before.tabs, after.tabs)
        removedTabs = Self.removed(before.tabs, after.tabs)
        puts += Self.ordered(tabs).compactMap { after.tabs[$0].map(RecordMutation.putTab) }
        parents = Self.changed(before.membership, after.membership)
        let removedParents = Self.removed(before.membership, after.membership)
        puts += Self.ordered(parents).compactMap { parent in
            after.membership[parent].map { .putMembership(parent, Array($0)) }
        }
        parents.formUnion(removedParents)
        for record in after.archive where before.archive[id: record.id] != record {
            archive.insert(record.id)
            puts.append(.putArchive(record))
        }
        removedArchive = Set(before.archive.ids).subtracting(after.archive.ids)
        contents = Set(
            after.tabByContent.keys.filter { id in
                before.tabByContent[id] != after.tabByContent[id] || before.content(id) != after.content(id)
            })
        removedContents = Self.removed(before.tabByContent, after.tabByContent)
        deletes += Self.ordered(removedArchive).map(RecordMutation.deleteArchive)
        deletes += Self.ordered(removedParents).map(RecordMutation.deleteMembership)
        deletes += Self.ordered(removedTabs).map(RecordMutation.deleteTab)
        deletes += Self.ordered(removedFolders).map(RecordMutation.deleteFolder)
        deletes += Self.ordered(before.windows.subtracting(after.windows)).map(RecordMutation.deleteWindow)
        deletes += Self.ordered(removedSpaces).map(RecordMutation.deleteSpace)
        mutations = puts + deletes
    }

    private static func changed<Key: Hashable, Value: Equatable>(
        _ before: [Key: Value], _ after: [Key: Value]
    ) -> Set<Key> {
        Set(after.filter { before[$0.key] != $0.value }.keys)
    }

    private static func removed<Key: Hashable, Value>(_ before: [Key: Value], _ after: [Key: Value]) -> Set<Key> {
        Set(before.keys.filter { after[$0] == nil })
    }

    private static func ordered<Key: Hashable>(_ keys: Set<Key>) -> [Key] {
        keys.sorted { "\($0)" < "\($1)" }
    }
}
