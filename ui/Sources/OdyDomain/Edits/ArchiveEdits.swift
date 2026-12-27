import Foundation
import OdyIdentity

extension ContextRecords {
    mutating func archive(_ ids: [TabID], _ reason: ArchiveRecord.Reason, at date: Date) throws(EditRejection) {
        for id in ids {
            let tab = try require(tab: id)
            guard let key = root(of: .tab(id)) else { throw EditRejection(.unknownRecord, "\(id)") }
            let origin = archiveOrigin(of: key.space)
            detach(.tab(id))
            discard(.tab(id))
            for content in tab.contents {
                record(content, named: tab.isSplit ? nil : tab.customTitle, origin: origin, reason, at: date)
            }
        }
    }

    mutating func archiveContent(
        _ id: ContentID, _ reason: ArchiveRecord.Reason, at date: Date
    ) throws(EditRejection) {
        let owner = try requireOwner(of: id)
        guard let content = owner.contents[id: id], let key = root(of: .tab(owner.id)) else {
            throw EditRejection(.unknownRecord, "\(id)")
        }
        try removeContent(id)
        record(content, named: nil, origin: archiveOrigin(of: key.space), reason, at: date)
    }

    private mutating func record(
        _ content: Content, named customTitle: String?, origin: ArchiveRecord.Origin?,
        _ reason: ArchiveRecord.Reason, at date: Date
    ) {
        guard !context.isPrivate else { return }
        var content = content
        content.session = nil
        file(
            ArchiveRecord(
                content: content, customTitle: customTitle, origin: origin, archivedAt: date, reason: reason))
    }

    mutating func restoreArchived(
        _ entry: ArchiveEntryID, as tab: TabID, into key: ContainerKey, at index: Int?
    ) throws(EditRejection) {
        guard let record = archive[id: entry] else { throw EditRejection(.unknownRecord, "\(entry)") }
        guard tabs[tab] == nil, tabByContent[record.content.id] == nil else {
            throw EditRejection(.identityInUse, "\(tab)")
        }
        try checkContainer(key)
        archive.remove(id: entry)
        store(Tab(id: tab, contents: [record.content], customTitle: record.customTitle))
        attach([.tab(tab)], to: .container(key), at: index)
    }

    mutating func putArchive(_ record: ArchiveRecord) throws(EditRejection) {
        guard !context.isPrivate else { throw EditRejection(.scope, "\(record.id)") }
        guard tabByContent[record.content.id] == nil else { throw EditRejection(.identityInUse, "\(record.id)") }
        file(record)
    }

    mutating func deleteArchived(_ entry: ArchiveEntryID) throws(EditRejection) {
        guard archive.remove(id: entry) != nil else { throw EditRejection(.unknownRecord, "\(entry)") }
    }
}
