import OdyDomain
import OdyIdentity

package protocol DurableBatch: Sendable {
    var revisions: ClosedRange<Revision> { get }
    var isCoalescable: Bool { get }
    func merged(with later: Self) -> Self
}

package struct ContextBatch: DurableBatch, Equatable {
    package let revisions: ClosedRange<Revision>
    package let mutations: [RecordMutation]

    package init(revisions: ClosedRange<Revision>, mutations: [RecordMutation]) {
        self.revisions = revisions
        self.mutations = mutations
    }

    package init(_ change: TabStoreChange) {
        self.init(revisions: change.revision...change.revision, mutations: change.changes.mutations)
    }

    package var isCoalescable: Bool { mutations.allSatisfy { Self.replacedTab(by: $0) != nil } }

    package func merged(with later: ContextBatch) -> ContextBatch {
        let replaced = Set(later.mutations.compactMap(Self.replacedTab))
        let kept = mutations.filter { mutation in Self.replacedTab(by: mutation).map { !replaced.contains($0) } ?? true
        }
        return ContextBatch(
            revisions: revisions.lowerBound...later.revisions.upperBound, mutations: kept + later.mutations)
    }

    private static func replacedTab(by mutation: RecordMutation) -> TabID? {
        if case .putTab(let tab) = mutation { tab.id } else { nil }
    }
}

package struct ApplicationBatch: DurableBatch, Equatable {
    package let revisions: ClosedRange<Revision>
    package let mutations: [ApplicationMutation]

    package init(revisions: ClosedRange<Revision>, mutations: [ApplicationMutation]) {
        self.revisions = revisions
        self.mutations = mutations
    }

    package var isCoalescable: Bool { mutations.allSatisfy { $0.replacedValue != nil } }

    package func merged(with later: ApplicationBatch) -> ApplicationBatch {
        let replaced = Set(later.mutations.compactMap(\.replacedValue))
        let kept = mutations.filter { mutation in mutation.replacedValue.map { !replaced.contains($0) } ?? true }
        return ApplicationBatch(
            revisions: revisions.lowerBound...later.revisions.upperBound, mutations: kept + later.mutations)
    }
}
