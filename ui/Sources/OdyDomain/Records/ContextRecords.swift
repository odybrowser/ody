import IdentifiedCollections
import OdyIdentity
import OrderedCollections

package struct ContextRecords: Equatable, Sendable {
    package let context: ContextID
    package internal(set) var spaces: [SpaceID: Space] = [:]
    package internal(set) var windows: Set<WindowID> = []
    package internal(set) var membership: [ParentID: OrderedSet<ItemID>] = [:]
    package internal(set) var folders: [FolderID: Folder] = [:]
    package internal(set) var tabs: [TabID: Tab] = [:]
    package internal(set) var archive: IdentifiedArrayOf<ArchiveRecord> = []
    package internal(set) var transfers: [MoveID: TransferRecord] = [:]
    package internal(set) var parentByItem: [ItemID: ParentID] = [:]
    package internal(set) var tabByContent: [ContentID: TabID] = [:]

    package init(context: ContextID) {
        self.context = context
    }

    package init(
        context: ContextID, spaces: [Space], windows: Set<WindowID>, membership: [ParentID: [ItemID]],
        folders: [Folder], tabs: [Tab], archive: [ArchiveRecord], transfers: [TransferRecord] = []
    ) throws(InvariantViolation) {
        self.context = context
        self.windows = windows
        self.spaces = try Self.unique(spaces, .uniqueRecords)
        self.folders = try Self.unique(folders, .uniqueRecords)
        self.tabs = try Self.unique(tabs, .uniqueRecords)
        self.transfers = try Self.unique(transfers, .uniqueRecords)
        for (parent, items) in membership {
            let ordered = OrderedSet(items)
            guard ordered.count == items.count else { throw InvariantViolation(.uniqueSiblings, "\(parent)") }
            self.membership[parent] = ordered
        }
        for record in archive {
            guard self.archive.append(record).inserted else {
                throw InvariantViolation(.uniqueRecords, "\(record.id)")
            }
        }
        parentByItem = try derivedParents()
        tabByContent = try derivedOwners()
        try validate()
    }

    private static func unique<Record: Identifiable>(
        _ records: [Record], _ rule: InvariantViolation.Rule
    ) throws(InvariantViolation) -> [Record.ID: Record] {
        var result: [Record.ID: Record] = [:]
        for record in records where result.updateValue(record, forKey: record.id) != nil {
            throw InvariantViolation(rule, "\(record.id)")
        }
        return result
    }
}
