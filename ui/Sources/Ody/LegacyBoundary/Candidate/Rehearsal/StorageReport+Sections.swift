#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain
    import OdyPersistence

    extension StorageReport {
        struct Database: Encodable {
            let name: String
            let memoryRevision: Revision
            let durableRevision: Revision?
            let storedRevision: Revision?
            let matches: Bool
            let counts: [String: Int]
        }

        struct Link: Encodable {
            let context: ContextID
            let content: ContentID
            let session: Int32
            let window: WindowID?
            let generation: UInt64
        }

        struct Sessions: Encodable {
            let generation: UInt64
            let pending: [Link]
            let links: [Link]
            let awaiting: [SessionReconciler.Expected]
            let resolved: Int
            let registrationFinished: Bool
            let obsoleteAtStart: Int
            let fallbacks: Int
            let outcomes: [RestoreOutcome]
        }

        struct Transfer: Encodable {
            let context: ContextID
            let move: MoveID
            let role: TransferRecord.Role
            let phase: TransferRecord.Phase
            let peer: ProfileID
            let tab: TabID
            let contents: [ContentID]
            let original: TabID?
        }

        struct Backup: Encodable {
            let id: String
            let reason: String
            let generation: UUID
            let files: Int
            let summary: BackupSummary?
            let failure: String?
        }
    }

    extension StorageReport.Sessions {
        @MainActor
        init(_ storage: CandidateStorage) {
            let reconciler = storage.sessions
            func link(_ context: ContextID, _ content: ContentID, _ link: SessionLink) -> StorageReport.Link {
                StorageReport.Link(
                    context: context, content: content, session: link.session.rawValue, window: link.window,
                    generation: link.generation)
            }
            generation = reconciler.generation
            pending = reconciler.claims.pending.sorted { "\($0.key.content)" < "\($1.key.content)" }.map {
                link($0.key.context, $0.key.content, $0.value)
            }
            links = storage.stores.regularStores.flatMap { store in
                store.records.tabs.values.flatMap(\.contents).filter { $0.session != nil }
                    .sorted { "\($0.id)" < "\($1.id)" }.compactMap { content in
                        content.session.map { link(store.context, content.id, $0) }
                    }
            }
            awaiting = reconciler.awaiting.sorted {
                "\($0.window)\($0.context.profile)" < "\($1.window)\($1.context.profile)"
            }
            resolved = reconciler.resolved.count
            registrationFinished = reconciler.isRegistrationFinished
            obsoleteAtStart = reconciler.obsoleteAtStart
            fallbacks = reconciler.fallbacks
            outcomes = reconciler.outcomes
        }
    }
#endif
