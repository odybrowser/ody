import Foundation
import OdyDomain

@MainActor
package final class StorageCoordinator: TabJournal {
    package let stores: ContextStores
    package let application: ApplicationStore
    package private(set) var isFrozen = false
    package private(set) var isSuperseded = false
    package private(set) var unjournaled = 0
    package var changed: () -> Void = {}
    private var queues: [ContextID: WriteQueue<ContextBatch>] = [:]
    private let applicationQueue: WriteQueue<ApplicationBatch>
    private let held: HeldReferences
    private let policy: WritePolicy
    private let makeContext: (ContextID) throws -> any ContextStorage
    private let retireContext: (ContextID) -> Void

    package init(
        stores: ContextStores, application: ApplicationStore, storage: any ApplicationStorage,
        contexts: [any ContextStorage], held: HeldReferences, policy: WritePolicy = WritePolicy(),
        retireContext: @escaping (ContextID) -> Void = { _ in },
        makeContext: @escaping (ContextID) throws -> any ContextStorage
    ) {
        self.stores = stores
        self.application = application
        self.held = held
        self.policy = policy
        self.makeContext = makeContext
        self.retireContext = retireContext
        applicationQueue = WriteQueue(
            name: "application", durableRevision: application.revision, policy: policy, write: storage.write)
        applicationQueue.changed = { [weak self] in self?.applicationChanged() }
        for storage in contexts {
            guard let store = stores.store(storage.context) else { continue }
            attach(store, to: storage)
        }
        application.journal = { [weak self] in self?.applicationQueue.enqueue($0) }
        application.admission = { [weak self] replacing in
            self.map { !$0.isSuperseded && (replacing || !$0.applicationQueue.isBlocked) } ?? true
        }
        stores.directoryJournal = { [weak self] in self?.record($0) }
        record(stores.directory)
    }

    package func rejection(ofCommitIn context: ContextID) -> EditRejection? {
        guard !isSuperseded else { return EditRejection(.storageSuperseded, "\(context)") }
        guard let queue = queues[context], queue.isBlocked else { return nil }
        return EditRejection(.storageBacklog, "\(context)")
    }

    package func committed(_ change: TabStoreChange) {
        guard !change.context.isPrivate else { return }
        guard let queue = queues[change.context] else {
            unjournaled += 1
            return
        }
        queue.enqueue(ContextBatch(change))
    }

    package func openContext(_ profile: ProfileID) throws -> TabStore {
        let context = ContextID(profile: profile, mode: .regular)
        if let store = stores.store(context) { return store }
        let storage = try makeContext(context)
        let store = try stores.openRegular(profile: profile)
        attach(store, to: storage)
        return store
    }

    @discardableResult
    package func closeContext(_ profile: ProfileID) -> Bool {
        let context = ContextID(profile: profile, mode: .regular)
        guard !isFrozen, !isSuperseded, stores.closeRegular(profile: profile) else { return false }
        queues[context] = nil
        retireContext(context)
        return true
    }

    package var contexts: [ContextID] { queues.keys.sorted { "\($0.profile)" < "\($1.profile)" } }

    package func durableRevision(of context: ContextID) -> Revision? { queues[context]?.durableRevision }

    package var isSaved: Bool {
        isDirectoryRecorded && applicationQueue.isSaved && queues.values.allSatisfy(\.isSaved)
    }

    @discardableResult
    package func flush() -> Bool {
        var saved = true
        for context in contexts { saved = (queues[context]?.flush() ?? true) && saved }
        if !isDirectoryRecorded {
            applicationQueue.flush()
            record(stores.directory)
        }
        return isDirectoryRecorded && applicationQueue.flush() && saved
    }

    @discardableResult
    package func flush(_ context: ContextID) -> Bool { queues[context]?.flush() ?? false }

    package func freeze() {
        isFrozen = true
        applicationQueue.freeze()
        for queue in queues.values { queue.freeze() }
    }

    package func supersede() {
        isSuperseded = true
        freeze()
    }

    package var status: StorageStatus {
        StorageStatus(
            queues: [applicationQueue.status] + contexts.compactMap { queues[$0]?.status }, isFrozen: isFrozen,
            unjournaled: unjournaled)
    }

    package func setPolicy(_ policy: WritePolicy) {
        applicationQueue.policy = policy
        for queue in queues.values { queue.policy = policy }
    }

    private func attach(_ store: TabStore, to storage: any ContextStorage) {
        let queue = WriteQueue<ContextBatch>(
            name: "\(storage.context.profile)", durableRevision: store.revision, policy: policy, write: storage.write)
        queue.changed = { [weak self] in self?.changed() }
        queues[storage.context] = queue
        store.journal = self
    }

    private var isDirectoryRecorded: Bool {
        isFrozen || application.records.directory == held.merged(with: stores.directory.references)
    }

    private func applicationChanged() {
        if !applicationQueue.isBlocked, !isDirectoryRecorded { record(stores.directory) }
        changed()
    }

    private func record(_ directory: SpaceDirectory) {
        application.commit(.setDirectory(held.merged(with: directory.references)))
    }
}
