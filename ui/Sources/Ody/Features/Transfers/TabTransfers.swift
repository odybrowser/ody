import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabTransfers {
    package struct Dependencies {
        package var closePages: @MainActor ([ContentID], ContextID) async -> Bool
        package var flush: @MainActor (ContextID) -> Bool
        package var now: @MainActor () -> Date
        package var retryDelay: @MainActor (Int) -> Duration
        package var refused: @MainActor () -> Void

        package init(
            closePages: @escaping @MainActor ([ContentID], ContextID) async -> Bool,
            flush: @escaping @MainActor (ContextID) -> Bool, now: @escaping @MainActor () -> Date = { .now },
            retryDelay: @escaping @MainActor (Int) -> Duration = { WritePolicy().retryDelay(after: $0) },
            refused: @escaping @MainActor () -> Void = {}
        ) {
            self.closePages = closePages
            self.flush = flush
            self.now = now
            self.retryDelay = retryDelay
            self.refused = refused
        }
    }

    let stores: ContextStores
    let dependencies: Dependencies
    package internal(set) var plans: [MoveID: TransferPlan] = [:]
    var completion: Task<Void, Never>?
    var waiters: [(moves: Set<MoveID>, continuation: CheckedContinuation<Void, Never>)] = []

    package init(stores: ContextStores, dependencies: Dependencies) {
        self.stores = stores
        self.dependencies = dependencies
    }

    package var unresolved: [MoveID] {
        let stored = stores.regularStores.flatMap { $0.records.transfers.values.filter { !$0.isResolved }.map(\.id) }
        return Set(stored + plans.keys).sorted { "\($0)" < "\($1)" }
    }

    package func blocksDeletion(of profile: ProfileID) -> Bool {
        plans.values.contains { $0.request.source.profile == profile || $0.request.destination.profile == profile }
            || stores.regularStores.contains { store in
                store.records.transfers.values.contains {
                    !$0.isResolved && (store.context.profile == profile || $0.peer == profile)
                }
            }
    }

    package func run(_ request: TransferRequest) async throws -> MoveID {
        try await transfer(request).id
    }

    package func transfer(_ request: TransferRequest) async throws -> TransferPlan {
        do {
            return try await finish(prepare(request))
        } catch {
            if (error as? TransferFailure)?.isStorage == true { dependencies.refused() }
            throw error
        }
    }

    private func finish(_ prepared: TransferPlan) async throws -> TransferPlan {
        do {
            try await approve(prepared.id)
            let plan = try plan(prepared.id)
            try stage(plan.id)
            try decide(plan.id)
            try publish(plan.id)
            try acknowledge(plan.id)
            try retire(plan.id)
            try release(plan.id)
            return plan
        } catch {
            let decided = (try? decision(prepared.id)) != nil
            if !decided { try? cancel(prepared.id) }
            finishLater()
            throw decided ? TransferFailure.interrupted(prepared.id) : error
        }
    }

    package func reserves(_ content: ContentID) -> Bool {
        plans.values.contains { $0.original.tab.contents[id: content] != nil }
    }

    package func prepare(_ request: TransferRequest) throws -> TransferPlan {
        guard !request.source.isPrivate, !request.destination.isPrivate else { throw TransferFailure.privateContext }
        guard request.source != request.destination else { throw TransferFailure.sameContext }
        guard let source = stores.store(request.source) else { throw TransferFailure.unavailable(request.source) }
        guard let destination = stores.store(request.destination) else {
            throw TransferFailure.unavailable(request.destination)
        }
        guard !plans.values.contains(where: { $0.request.tab == request.tab }) else {
            throw TransferFailure.reserved(request.tab)
        }
        guard let original = source.records.closedTab(request.tab) else {
            throw TransferFailure.rejected(EditRejection(.unknownRecord, "\(request.tab)"))
        }
        let recreated = original.tab.recreated()
        let placed = TabEdit.insertTab(recreated, into: .container(request.container), at: request.index)
        if let rejection = destination.rejection(of: [placed]) { throw TransferFailure.rejected(rejection) }
        let plan = TransferPlan(
            id: .fresh(), request: request, original: original, recreated: recreated,
            startedAt: dependencies.now())
        plans[plan.id] = plan
        return plan
    }

    package func approve(_ id: MoveID) async throws {
        let plan = try plan(id)
        let contents = plan.original.tab.contents.ids
        guard await dependencies.closePages(contents.elements, plan.request.source) else {
            try? cancel(id)
            throw TransferFailure.denied
        }
        guard plans[id] != nil, stores.store(plan.request.destination)?.records.transfers[id] == nil,
            let current = stores.store(plan.request.source)?.records.closedTab(plan.request.tab),
            current.tab.contents.ids == contents
        else { return }
        plans[id] = TransferPlan(
            id: id, request: plan.request, original: current, recreated: current.tab.recreated(as: plan.recreated),
            startedAt: plan.startedAt)
    }

    package func cancel(_ id: MoveID) throws {
        let plan = try plan(id)
        guard stores.store(plan.request.source)?.records.transfers[id] == nil else {
            throw TransferFailure.committed(id)
        }
        if let destination = stores.store(plan.request.destination), destination.records.transfers[id] != nil {
            try commit([.deleteTransfer(id)], to: destination)
        }
        plans[id] = nil
    }

    func plan(_ id: MoveID) throws -> TransferPlan {
        guard let plan = plans[id] else { throw TransferFailure.unknown(id) }
        return plan
    }

    func store(_ context: ContextID) throws -> TabStore {
        guard let store = stores.store(context) else { throw TransferFailure.unavailable(context) }
        return store
    }

    func commit(_ edits: [TabEdit], to store: TabStore) throws {
        do throws(EditRejection) {
            try store.commit(edits)
        } catch {
            throw TransferFailure.rejected(error)
        }
    }

    func save(_ context: ContextID) throws {
        guard dependencies.flush(context) else { throw TransferFailure.unsaved(context) }
    }
}
