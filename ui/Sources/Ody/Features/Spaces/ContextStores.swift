import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class ContextStores {
    package let observation = StoreObservation()
    package var changed: (TabStoreChange) -> Void = { _ in }
    package var stores: [ContextID: TabStore] {
        observation.track()
        return held
    }
    package var directory: SpaceDirectory {
        observation.track()
        return listed
    }
    package var directoryJournal: (SpaceDirectory) -> Void = { _ in }
    private var held: [ContextID: TabStore] = [:]
    private var listed: SpaceDirectory
    private var followers: [UUID: AsyncStream<SpaceDirectory>.Continuation] = [:]

    package init(
        _ records: [ContextRecords], directory: [SpaceReference], revisions: [ContextID: Revision] = [:]
    ) throws {
        listed = SpaceDirectory(directory)
        if let violation = Self.violations(in: records, directory: listed).first { throw violation }
        for record in records {
            held[record.context] = follow(
                try TabStore(record, revision: revisions[record.context] ?? 0, admission: self))
        }
    }

    package func store(_ context: ContextID) -> TabStore? { stores[context] }

    package func store(owning space: SpaceID) -> TabStore? {
        directory.context(of: space).flatMap { stores[$0] }
            ?? stores.values.first { $0.records.spaces[space] != nil }
    }

    package var regularStores: [TabStore] {
        stores.values.filter { !$0.context.isPrivate }.sorted { "\($0.context.profile)" < "\($1.context.profile)" }
    }

    package func addSpace(
        _ space: Space, in context: ContextID, at index: Int? = nil, then edits: [TabEdit] = []
    ) throws(EditRejection) {
        guard let store = stores[context] else { throw EditRejection(.targetUnavailable, "\(context)") }
        var wanted = directory
        if space.isShared, !context.isPrivate {
            wanted.insert(SpaceReference(context: context, space: space.id), at: index)
        }
        try commit([.addSpace(space)] + edits, to: store, listing: wanted)
    }

    package func removeSpace(_ space: SpaceID, after edits: [TabEdit] = []) throws(EditRejection) {
        guard let store = store(owning: space) else { throw EditRejection(.unknownRecord, "\(space)") }
        var wanted = directory
        wanted.remove(space)
        try commit(edits + [.removeSpace(space)], to: store, listing: wanted)
    }

    package func rejection(ofRemoving space: SpaceID, after edits: [TabEdit] = []) -> EditRejection? {
        guard let store = store(owning: space) else { return EditRejection(.unknownRecord, "\(space)") }
        let previous = listed
        listed.remove(space)
        defer { listed = previous }
        return store.rejection(of: edits + [.removeSpace(space)])
    }

    package func moveSpace(_ space: SpaceID, to index: Int) {
        let previous = listed
        listed.move(space, to: index)
        publish(since: previous)
    }

    package func directoryChanges() -> AsyncStream<SpaceDirectory> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<SpaceDirectory>.makeStream()
        followers[id] = continuation
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in self?.followers[id] = nil }
        }
        return stream
    }

    package func openRegular(profile: ProfileID) throws(EditRejection) -> TabStore {
        let context = ContextID(profile: profile, mode: .regular)
        if let store = stores[context] { return store }
        guard let store = try? TabStore(ContextRecords(context: context), admission: self) else {
            throw EditRejection(.targetUnavailable, "\(context)")
        }
        held[context] = follow(store)
        observation.changed()
        return store
    }

    package func openPrivate(profile: ProfileID, window: WindowID, space: Space) throws(EditRejection) -> TabStore {
        let context = ContextID(profile: profile, mode: .incognito)
        let store = stores[context] ?? (try? TabStore(ContextRecords(context: context), admission: self))
        guard let store else { throw EditRejection(.targetUnavailable, "\(context)") }
        try follow(store).commit([.recognizeWindow(window), .addSpace(space)])
        held[context] = store
        observation.changed()
        return store
    }

    package func closeRegular(profile: ProfileID) -> Bool {
        let context = ContextID(profile: profile, mode: .regular)
        guard let store = held[context], !listed.references.contains(where: { $0.context == context }) else {
            return false
        }
        store.end()
        held[context] = nil
        observation.changed()
        return true
    }

    package func closePrivate(window: WindowID) {
        for (context, store) in stores where context.isPrivate && store.records.windows.contains(window) {
            _ = try? store.commit(.retireWindow(window))
            guard store.records.windows.isEmpty else { continue }
            store.end()
            held[context] = nil
            observation.changed()
        }
    }

    private func commit(_ edits: [TabEdit], to store: TabStore, listing wanted: SpaceDirectory) throws(EditRejection) {
        let previous = listed
        listed = wanted
        do throws(EditRejection) {
            try store.commit(edits)
        } catch {
            listed = previous
            throw error
        }
        publish(since: previous)
    }

    private func follow(_ store: TabStore) -> TabStore {
        store.committed = { [weak self] change in
            self?.observation.changed()
            self?.changed(change)
        }
        return store
    }

    private func publish(since previous: SpaceDirectory) {
        guard listed != previous else { return }
        observation.changed()
        directoryJournal(listed)
        for follower in followers.values { follower.yield(listed) }
    }
}
