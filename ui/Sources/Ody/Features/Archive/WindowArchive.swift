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

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package func start() {
        refresh()
        let directory = stores.directoryChanges()
        lifetime.run(ObjectIdentifier(stores)) { [weak self] in
            for await _ in directory { self?.refresh() }
        }
        for store in stores.regularStores {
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
            }
        }
    }

    package func end() {
        lifetime.end()
    }

    package func restore(_ id: UUID) {
        let entry = ArchiveEntryID(id)
        guard let store = store(holding: entry), let list = destination(of: entry, in: store) else { return }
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

    private func destination(of entry: ArchiveEntryID, in store: TabStore) -> ContainerKey? {
        var spaces = [shownSpace(), stores.directory.references.first { $0.context == store.context }?.space]
        if case .space(let origin) = store.records.archive[id: entry]?.origin { spaces.insert(origin, at: 0) }
        return spaces.lazy.compactMap { store.ordinaryList(of: self.window, showing: $0) }.first
    }
}
