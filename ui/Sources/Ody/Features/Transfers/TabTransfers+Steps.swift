import Foundation
import OdyDomain
import OdyIdentity

extension TabTransfers {
    package func stage(_ id: MoveID) throws {
        let plan = try plan(id)
        let destination = try store(plan.request.destination)
        if destination.records.transfers[id] == nil {
            try commit([.putTransfer(plan.record(as: .destination, in: .staged))], to: destination)
        }
        try save(plan.request.destination)
    }

    package func decide(_ id: MoveID) throws {
        let plan = try plan(id)
        let source = try store(plan.request.source)
        guard try store(plan.request.destination).records.transfers[id] != nil else {
            throw TransferFailure.outOfOrder(id, .decide)
        }
        try save(plan.request.destination)
        if source.records.transfers[id] == nil {
            let original = plan.original
            guard source.records.tabs[original.tab.id]?.transferable == original.tab.transferable else {
                throw TransferFailure.rejected(EditRejection(.changedSince, "tab \(original.tab.id)"))
            }
            try commit(
                [
                    .expect([
                        .place(.tab(original.tab.id), in: original.parent, among: original.siblings),
                        .contents(original.tab.id, original.tab.contents.ids.elements),
                    ]),
                    .removeItems([.tab(original.tab.id)]),
                    .putTransfer(plan.record(as: .source, in: .decided)),
                ], to: source)
        }
        try save(plan.request.source)
    }

    package func publish(_ id: MoveID) throws {
        let (decision, source) = try decision(id)
        try save(source.context)
        let destination = try store(ContextID(profile: decision.peer, mode: .regular))
        if destination.records.transfers[id].map({ $0.phase < .published }) ?? true,
            destination.records.tabs[decision.tab.id] == nil
        {
            let published = TransferRecord(
                id: id, role: .destination, peer: source.context.profile, phase: .published, tab: decision.tab,
                destination: decision.destination, index: decision.index, original: nil,
                startedAt: decision.startedAt)
            let edits = { (parent: ParentID, index: Int?) -> [TabEdit] in
                [.putTransfer(published), .insertTab(decision.tab, into: parent, at: index)]
            }
            let parent = placement(of: decision, in: destination) { destination.rejection(of: edits($0, $1)) == nil }
            try commit(edits(parent.0, parent.1), to: destination)
        }
        try save(destination.context)
    }

    package func acknowledge(_ id: MoveID) throws {
        let (decision, source) = try decision(id)
        let destination = try store(ContextID(profile: decision.peer, mode: .regular))
        guard destination.records.transfers[id]?.phase == .published else {
            throw TransferFailure.outOfOrder(id, .acknowledge)
        }
        try save(destination.context)
        if decision.phase < .finished { try commit([.putTransfer(decision.advanced(to: .finished))], to: source) }
        try save(source.context)
    }

    package func retire(_ id: MoveID) throws {
        let (decision, source) = try decision(id)
        guard decision.phase == .finished else { throw TransferFailure.outOfOrder(id, .retire) }
        try save(source.context)
        let destination = try store(ContextID(profile: decision.peer, mode: .regular))
        if destination.records.transfers[id] != nil { try commit([.deleteTransfer(id)], to: destination) }
        try save(destination.context)
    }

    package func release(_ id: MoveID) throws {
        let (decision, source) = try decision(id)
        guard decision.phase == .finished else { throw TransferFailure.outOfOrder(id, .release) }
        let destination = try store(ContextID(profile: decision.peer, mode: .regular))
        guard destination.records.transfers[id] == nil else { throw TransferFailure.outOfOrder(id, .release) }
        try commit([.deleteTransfer(id)], to: source)
        plans[id] = nil
        _ = dependencies.flush(source.context)
    }

    func decision(_ id: MoveID) throws -> (TransferRecord, TabStore) {
        for store in stores.regularStores {
            if let record = store.records.transfers[id], record.role == .source { return (record, store) }
        }
        throw TransferFailure.unknown(id)
    }

    private func placement(
        of decision: TransferRecord, in destination: TabStore, fits: (ParentID, Int?) -> Bool
    ) -> (ParentID, Int?) {
        let wanted = ParentID.container(decision.destination)
        if fits(wanted, decision.index) { return (wanted, decision.index) }
        let space = decision.destination.space
        let windows = destination.records.windows.sorted { "\($0)" < "\($1)" }
        let lists = windows.map { ParentID.container(.ordinary(space, $0)) } + [.container(.pinned(space))]
        return (lists.first { fits($0, nil) } ?? wanted, nil)
    }
}
