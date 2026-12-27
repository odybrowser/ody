import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package protocol RecordAdmission: AnyObject {
    func rejection(of records: ContextRecords) -> EditRejection?
}

@MainActor
package final class TabStore {
    package private(set) var records: ContextRecords
    package private(set) var revision: Revision
    package weak var journal: (any TabJournal)?
    package var committed: (TabStoreChange) -> Void = { _ in }
    private var observers: [UUID: AsyncStream<TabStoreChange>.Continuation] = [:]
    private weak var admission: (any RecordAdmission)?

    package init(
        _ records: ContextRecords, revision: Revision = 0, admission: (any RecordAdmission)? = nil
    ) throws(InvariantViolation) {
        try records.validate()
        self.records = records
        self.revision = revision
        self.admission = admission
    }

    package var context: ContextID { records.context }

    @discardableResult
    package func commit(_ edits: [TabEdit]) throws(EditRejection) -> TabStoreChange {
        let prepared: (records: ContextRecords, inverse: [TabEdit]?)
        do throws(EditRejection) {
            prepared = try prepare(edits)
        } catch {
            journal?.refused(edits, with: error)
            throw error
        }
        let changes = RecordChanges(from: records, to: prepared.records)
        guard !changes.isEmpty else {
            return TabStoreChange(context: context, revision: revision, changes: changes, inverse: nil)
        }
        records = prepared.records
        revision += 1
        let change = TabStoreChange(
            context: context, revision: revision, changes: changes, inverse: prepared.inverse)
        journal?.committed(change)
        committed(change)
        for observer in observers.values { observer.yield(change) }
        return change
    }

    @discardableResult
    package func commit(_ edit: TabEdit) throws(EditRejection) -> TabStoreChange {
        try commit([edit])
    }

    package func rejection(of edits: [TabEdit]) -> EditRejection? {
        do throws(EditRejection) {
            _ = try prepare(edits)
            return nil
        } catch {
            return error
        }
    }

    package func changes() -> AsyncStream<TabStoreChange> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<TabStoreChange>.makeStream()
        observers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in self?.observers[id] = nil }
        }
        return stream
    }

    package func end() {
        for observer in observers.values { observer.finish() }
        observers.removeAll()
    }

    private func prepare(_ edits: [TabEdit]) throws(EditRejection) -> (records: ContextRecords, inverse: [TabEdit]?) {
        var candidate = records
        var inverses: [[TabEdit]]? = []
        for edit in edits {
            let before = candidate
            try candidate.apply(edit)
            if let inverse = before.inverse(of: edit, applied: candidate) {
                inverses?.append(inverse)
            } else {
                inverses = nil
            }
        }
        do throws(InvariantViolation) {
            try candidate.validate()
        } catch {
            throw EditRejection(.invariant, "\(error.rule.rawValue) \(error.subject)")
        }
        if let rejection = admission?.rejection(of: candidate) { throw rejection }
        if candidate != records, let rejection = journal?.rejection(ofCommitIn: context) { throw rejection }
        return (candidate, inverses.map { $0.reversed().flatMap { $0 } })
    }
}
