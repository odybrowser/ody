import OdyDomain

@MainActor
package final class ContextStores {
    package private(set) var stores: [ContextID: TabStore] = [:]
    package private(set) var directory: SpaceDirectory

    package init(_ records: [ContextRecords], directory: [SpaceReference]) throws(InvariantViolation) {
        self.directory = SpaceDirectory(directory)
        for record in records { stores[record.context] = try TabStore(record) }
    }

    package func store(_ context: ContextID) -> TabStore? { stores[context] }

    package func store(owning space: SpaceID) -> TabStore? {
        directory.context(of: space).flatMap { stores[$0] }
            ?? stores.values.first { $0.records.spaces[space] != nil }
    }

    package var regularStores: [TabStore] {
        stores.values.filter { !$0.context.isPrivate }.sorted { "\($0.context.profile)" < "\($1.context.profile)" }
    }

    package func addSpace(_ space: Space, in context: ContextID, at index: Int? = nil) throws(EditRejection) {
        guard let store = stores[context] else { throw EditRejection(.targetUnavailable, "\(context)") }
        try store.commit(.addSpace(space))
        if space.isShared, !context.isPrivate {
            directory.insert(SpaceReference(context: context, space: space.id), at: index)
        }
    }

    package func removeSpace(_ space: SpaceID) throws(EditRejection) {
        guard let store = store(owning: space) else { throw EditRejection(.unknownRecord, "\(space)") }
        try store.commit(.removeSpace(space))
        directory.remove(space)
    }

    package func moveSpace(_ space: SpaceID, to index: Int) {
        directory.move(space, to: index)
    }

    package func openPrivate(profile: ProfileID, window: WindowID, space: Space) throws(EditRejection) -> TabStore {
        let context = ContextID(profile: profile, mode: .incognito)
        let store = stores[context] ?? (try? TabStore(ContextRecords(context: context)))
        guard let store else { throw EditRejection(.targetUnavailable, "\(context)") }
        try store.commit([.recognizeWindow(window), .addSpace(space)])
        stores[context] = store
        return store
    }

    package func closePrivate(window: WindowID) {
        for (context, store) in stores where context.isPrivate && store.records.windows.contains(window) {
            _ = try? store.commit(.retireWindow(window))
            guard store.records.windows.isEmpty else { continue }
            store.end()
            stores[context] = nil
        }
    }
}
