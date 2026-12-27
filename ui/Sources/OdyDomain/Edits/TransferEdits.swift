import OdyIdentity

extension ContextRecords {
    mutating func putTransfer(_ record: TransferRecord) throws(EditRejection) {
        guard !context.isPrivate else { throw EditRejection(.scope, "\(record.id)") }
        if let known = transfers[record.id] {
            guard known.role == record.role, known.phase <= record.phase else {
                throw EditRejection(.transferPending, "\(record.id)")
            }
        } else if record.role == .destination, record.phase == .staged {
            guard tabs[record.tab.id] == nil else { throw EditRejection(.identityInUse, "\(record.tab.id)") }
            for content in record.tab.contents where tabByContent[content.id] != nil {
                throw EditRejection(.identityInUse, "\(content.id)")
            }
        }
        transfers[record.id] = record
    }

    mutating func deleteTransfer(_ id: MoveID) throws(EditRejection) {
        guard transfers.removeValue(forKey: id) != nil else { throw EditRejection(.unknownRecord, "\(id)") }
    }

    package func pendingTransfers(naming space: SpaceID) -> [MoveID] {
        transfers.values.filter { !$0.isResolved && $0.spaces.contains(space) }.map(\.id).sorted { "\($0)" < "\($1)" }
    }
}
