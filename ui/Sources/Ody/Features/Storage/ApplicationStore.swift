import Foundation

@MainActor
package final class ApplicationStore {
    package private(set) var records: ApplicationRecords
    package private(set) var revision: Revision
    package var journal: (ApplicationBatch) -> Void = { _ in }
    package var admission: (_ replacing: Bool) -> Bool = { _ in true }
    package var refused: ([ApplicationEdit]) -> Void = { _ in }

    package init(_ records: ApplicationRecords, revision: Revision = 0) {
        self.records = records
        self.revision = revision
    }

    @discardableResult
    package func commit(_ edits: [ApplicationEdit]) -> Bool {
        var candidate = records
        for edit in edits { candidate.apply(edit) }
        let mutations = records.mutations(to: candidate)
        guard !mutations.isEmpty else { return false }
        guard admission(mutations.allSatisfy { $0.replacedValue != nil }) else {
            refused(edits)
            return false
        }
        records = candidate
        revision += 1
        journal(ApplicationBatch(revisions: revision...revision, mutations: mutations))
        return true
    }

    @discardableResult
    package func commit(_ edit: ApplicationEdit) -> Bool { commit([edit]) }
}
