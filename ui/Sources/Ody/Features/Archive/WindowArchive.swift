import Foundation
import Observation
import OdyDomain
import OdyIdentity

@MainActor
@Observable
package final class WindowArchive: ArchiveReader {
    package private(set) var entries: [ArchiveEntry] = []
    package private(set) var spaces: [ArchiveSpace] = []
    @ObservationIgnored package var shownSpace: () -> SpaceID? = { nil }
    @ObservationIgnored private let stores: ContextStores
    @ObservationIgnored private let window: WindowID
    @ObservationIgnored private let lifetime = ControllerLifetime()
    @ObservationIgnored private var followed: [ContextID: TabStore] = [:]

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package func start() {
        follow()
        let directory = stores.directoryChanges()
        lifetime.run(ObjectIdentifier(stores)) { [weak self] in
            for await _ in directory { self?.follow() }
        }
    }

    private func follow() {
        let current = stores.regularStores
        for context in Array(followed.keys) where !current.contains(where: { $0.context == context }) {
            lifetime.cancel(context)
            followed[context] = nil
        }
        for store in current where followed[store.context] !== store {
            followed[store.context] = store
            let changes = store.changes()
            lifetime.run(store.context) { [weak self] in
                for await change in changes {
                    guard let self else { return }
                    let affected = change.changes
                    guard
                        !affected.archive.isEmpty || !affected.removedArchive.isEmpty || !affected.spaces.isEmpty
                            || !affected.removedSpaces.isEmpty
                    else { continue }
                    refresh()
                }
                guard !Task.isCancelled, let self else { return }
                if followed[store.context] === store { followed[store.context] = nil }
                follow()
            }
        }
        refresh()
    }

    package func end() {
        lifetime.end()
    }

    package func restore(_ id: UUID) {
        let entry = ArchiveEntryID(id)
        guard let (store, list) = destination(of: entry) else { return }
        let tab = TabID.fresh()
        _ = try? store.commit([.restoreArchived(entry, as: tab, into: list, at: 0), .markViewed(tab, at: .now)])
        refresh()
    }

    package func delete(_ id: UUID) {
        let entry = ArchiveEntryID(id)
        _ = try? store(holding: entry)?.commit(.deleteArchived(entry))
        refresh()
    }

    package func refresh() {
        let records = stores.regularStores.flatMap { $0.records.archive }
        entries = records.sorted { $0.archivedAt < $1.archivedAt }.map(ArchiveEntry.init)
        spaces = stores.directory.references.compactMap { reference in
            stores.store(reference.context)?.space(reference.space).map {
                ArchiveSpace(id: $0.id.rawValue, name: $0.name, icon: $0.icon)
            }
        }
    }

    private func store(holding entry: ArchiveEntryID) -> TabStore? {
        stores.regularStores.first { $0.records.archive[id: entry] != nil }
    }

    package func destination(
        of entry: ArchiveEntryID, preferring preferred: [SpaceID?] = []
    ) -> (store: TabStore, list: ContainerKey)? {
        guard let store = store(holding: entry) else { return nil }
        var spaces = preferred
        if case .space(let origin) = store.records.archive[id: entry]?.origin { spaces.append(origin) }
        spaces += [shownSpace(), stores.directory.references.first { $0.context == store.context }?.space]
        return spaces.lazy.compactMap { store.ordinaryList(of: self.window, showing: $0) }.first.map { (store, $0) }
    }
}
