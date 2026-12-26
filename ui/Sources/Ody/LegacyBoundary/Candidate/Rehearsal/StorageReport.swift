#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain
    import OdyPersistence

    struct StorageReport: Encodable {
        let label: String
        let generation: UUID
        let launch: CandidateStorageLaunch
        let status: StorageStatus
        let isSaved: Bool
        let isFrozen: Bool
        let isSuperseded: Bool
        let databases: [Database]
        let directory: [SpaceReference]
        let windows: [SavedWindow]
        let closedWindows: [ClosedWindow]
        let lastSpace: SpaceID?
        let sessions: Sessions
        let transfers: [Transfer]
        let unresolvedTransfers: [MoveID]
        let backups: [Backup]
        let unreadableBackups: [String]
        let privateLeaks: Int
        let files: [String]
        let faultsFired: Int
    }

    extension StorageReport {
        @MainActor
        init(label: String, model: CandidateModel) {
            let storage = model.storage
            self.label = label
            generation = storage.generation.id
            launch = storage.launch
            status = storage.coordinator.status
            isSaved = storage.coordinator.isSaved
            isFrozen = storage.coordinator.isFrozen
            isSuperseded = storage.coordinator.isSuperseded
            var databases: [Database] = []
            let stored = try? storage.generation.application.load()
            databases.append(
                Database(
                    name: ApplicationDatabase.name, memoryRevision: storage.application.revision,
                    durableRevision: status.queues.first?.durableRevision, storedRevision: stored?.revision,
                    matches: stored?.records == storage.application.records,
                    counts: (try? storage.generation.application.counts()) ?? [:]))
            for database in storage.contextDatabases {
                let loaded = try? database.load()
                let store = storage.stores.store(database.context)
                databases.append(
                    Database(
                        name: database.name, memoryRevision: store?.revision ?? 0,
                        durableRevision: storage.coordinator.durableRevision(of: database.context),
                        storedRevision: loaded?.revision, matches: loaded != nil && loaded?.records == store?.records,
                        counts: (try? database.counts()) ?? [:]))
            }
            self.databases = databases
            directory = storage.application.records.directory
            windows = storage.application.records.windows.values.sorted { "\($0.id)" < "\($1.id)" }
            closedWindows = storage.application.records.closed
            lastSpace = storage.application.records.lastSpace
            sessions = Sessions(storage)
            transfers = storage.stores.regularStores.flatMap { store in
                store.records.transfers.values.sorted { "\($0.id)" < "\($1.id)" }.map {
                    Transfer(
                        context: store.context, move: $0.id, role: $0.role, phase: $0.phase, peer: $0.peer,
                        tab: $0.tab.id, contents: $0.tab.contents.ids.elements, original: $0.original?.tab.id)
                }
            }
            unresolvedTransfers = storage.transfers.unresolved
            backups = storage.backups.list().map { backup in
                let verified = Result { try storage.backups.verify(backup) }
                var failure: String?
                if case .failure(let error) = verified { failure = (error as? StorageFault)?.name ?? "\(error)" }
                return Backup(
                    id: backup.id, reason: backup.manifest.reason, generation: backup.manifest.generation,
                    files: backup.manifest.files.count, summary: try? verified.get(), failure: failure)
            }
            unreadableBackups = storage.backups.unreadable()
            files = Self.files(under: storage.layout.root)
            privateLeaks = Self.leaks(of: Self.privateIdentifiers(model), under: storage.layout.root, files: files)
            faultsFired = FaultProbe.shared.fired
        }
    }
#endif
