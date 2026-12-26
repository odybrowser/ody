import Foundation
import OdyDomain

@MainActor
package final class ContextStores {
    package private(set) var stores: [ContextID: TabStore] = [:]
    package private(set) var directory: SpaceDirectory
    package var directoryJournal: (SpaceDirectory) -> Void = { _ in }
    private var followers: [UUID: AsyncStream<SpaceDirectory>.Continuation] = [:]

    package init(
        _ records: [ContextRecords], directory: [SpaceReference], revisions: [ContextID: Revision] = [:]
    ) throws {
        self.directory = SpaceDirectory(directory)
        if let violation = Self.violations(in: records, directory: self.directory).first { throw violation }
        for record in records {
            stores[record.context] = try TabStore(
                record, revision: revisions[record.context] ?? 0, admission: self)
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

    package func addSpace(_ space: Space, in context: ContextID, at index: Int? = nil) throws(EditRejection) {
        guard let store = stores[context] else { throw EditRejection(.targetUnavailable, "\(context)") }
        var listed = directory
        if space.isShared, !context.isPrivate {
            listed.insert(SpaceReference(context: context, space: space.id), at: index)
        }
        try commit(.addSpace(space), to: store, listing: listed)
    }

    package func removeSpace(_ space: SpaceID) throws(EditRejection) {
        guard let store = store(owning: space) else { throw EditRejection(.unknownRecord, "\(space)") }
        var listed = directory
        listed.remove(space)
        try commit(.removeSpace(space), to: store, listing: listed)
    }

    package func moveSpace(_ space: SpaceID, to index: Int) {
        let previous = directory
        directory.move(space, to: index)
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
        stores[context] = store
        return store
    }

    package func openPrivate(profile: ProfileID, window: WindowID, space: Space) throws(EditRejection) -> TabStore {
        let context = ContextID(profile: profile, mode: .incognito)
        let store = stores[context] ?? (try? TabStore(ContextRecords(context: context), admission: self))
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

    private func commit(_ edit: TabEdit, to store: TabStore, listing listed: SpaceDirectory) throws(EditRejection) {
        let previous = directory
        directory = listed
        do throws(EditRejection) {
            try store.commit(edit)
        } catch {
            directory = previous
            throw error
        }
        publish(since: previous)
    }

    private func publish(since previous: SpaceDirectory) {
        guard directory != previous else { return }
        directoryJournal(directory)
        for follower in followers.values { follower.yield(directory) }
    }
}
