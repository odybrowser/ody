import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyPersistence

@MainActor
final class CandidateStorage {
    let layout: StorageLayout
    let generation: OpenedGeneration
    let application: ApplicationStore
    let stores: ContextStores
    let coordinator: StorageCoordinator
    let sessions: SessionReconciler
    let transfers: TabTransfers
    let closedWindows: ClosedWindows
    let backups: BackupStore
    var launch: CandidateStorageLaunch
    private let databases: ContextDatabases
    private weak var legacy: SidebarStore?

    init(
        layout: StorageLayout, generation: OpenedGeneration, legacy: SidebarStore, launch: CandidateStorageLaunch
    ) throws {
        self.layout = layout
        self.generation = generation
        self.legacy = legacy
        self.launch = launch
        backups = BackupStore(layout: layout)
        let databases = ContextDatabases(generation.contexts.map(\.database))
        self.databases = databases
        let loaded = Set(generation.contexts.map(\.records.context))
        let unavailable = Set(generation.applicationRecords.directory.map(\.context)).subtracting(loaded)
        let held = HeldReferences(durable: generation.applicationRecords.directory, unavailable: unavailable)
        var directory = held.available.filter { reference in
            generation.contexts.contains {
                $0.records.context == reference.context && $0.records.spaces[reference.space]?.isShared == true
            }
        }
        self.launch.droppedReferences = held.available.count - directory.count
        for context in generation.contexts {
            for space in context.records.spaces.values.filter(\.isShared).sorted(by: { "\($0.id)" < "\($1.id)" })
            where !directory.contains(where: { $0.space == space.id }) {
                directory.append(SpaceReference(context: context.records.context, space: space.id))
                self.launch.addedReferences += 1
            }
        }
        stores = try ContextStores(
            generation.contexts.map(\.records), directory: directory,
            revisions: Dictionary(uniqueKeysWithValues: generation.contexts.map { ($0.records.context, $0.revision) }))
        application = ApplicationStore(generation.applicationRecords, revision: generation.applicationRevision)
        let blocked = Set(generation.quarantined.map(\.profile))
        coordinator = StorageCoordinator(
            stores: stores, application: application, storage: generation.application,
            contexts: generation.contexts.map(\.database), held: held
        ) { context in
            guard !blocked.contains(context.profile) else { throw StorageFault.exists("\(context.profile)") }
            let database = try generation.makeContext(context)
            databases.all.append(database)
            return database
        }
        let runtime = legacy.runtime
        let coordinator = coordinator
        transfers = TabTransfers(
            stores: stores,
            dependencies: TabTransfers.Dependencies(
                closePages: { contents, context in
                    await withCheckedContinuation { continuation in
                        runtime.close(contents, in: context) { result in
                            continuation.resume(returning: result.kept.isEmpty && result.busy.isEmpty)
                        }
                    }
                }, flush: { coordinator.flush($0) }))
        self.launch.recovered = transfers.recover()
        sessions = SessionReconciler(stores: stores, application: application)
        closedWindows = ClosedWindows(application: application, stores: stores)
    }

    func openContext(_ profile: ProfileID) throws -> TabStore {
        try coordinator.openContext(profile)
    }

    @discardableResult
    func capture() -> Bool {
        guard let legacy, !coordinator.isFrozen else { return true }
        let runtime = legacy.runtime
        var live: [ContentKey: LiveSession] = [:]
        for (key, entry) in runtime.index.contents where !key.context.isPrivate {
            guard let session = runtime.page(of: key)?.page.tabSessionID, session >= 0 else { continue }
            live[key] = LiveSession(session: TabSessionID(rawValue: session), window: entry.holder)
        }
        let captured = sessions.capture(live)
        for window in legacy.windows {
            closedWindows.capture(window.windowID, kind: window.style.kind, membership: window.membership())
        }
        let last = legacy.lastFocusedSpaceID.map(SpaceID.init)
        application.commit(.setLastSpace(last.flatMap { stores.directory.context(of: $0) == nil ? nil : $0 }))
        return captured
    }

    func captureAndFlush() -> Bool {
        let captured = capture()
        guard coordinator.flush() else { return false }
        return captured || (capture() && coordinator.flush())
    }

    func backup(reason: String) throws -> StoredBackup {
        if !transfers.unresolved.isEmpty { _ = transfers.recover() }
        guard transfers.unresolved.isEmpty else { throw CandidateStorageFailure.transfersPending }
        guard captureAndFlush() else { throw CandidateStorageFailure.unsaved }
        return try backups.capture(source, reason: reason)
    }

    func restore(_ backup: StoredBackup) throws -> GenerationManifest {
        let manifest = try RestoreOperation.restore(backup, layout: layout, replacing: generation.id) {
            try self.backup(reason: "preRestore")
        }
        coordinator.supersede()
        return manifest
    }

    var source: BackupSource {
        BackupSource(
            id: generation.id, files: generation.files, application: generation.application,
            contexts: contextDatabases, quarantined: generation.quarantined.map(\.profile))
    }

    var contextDatabases: [ContextDatabase] { databases.all }
}
