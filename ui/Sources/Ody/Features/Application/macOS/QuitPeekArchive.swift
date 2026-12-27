import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class QuitPeekArchive {
    private var written: [(context: ContextID, record: ArchiveRecord, previous: ArchiveRecord?)] = []

    func capture(in app: ApplicationScope) {
        let stores = app.stores.regularStores
        let before = Dictionary(uniqueKeysWithValues: stores.map { ($0.context, $0.records.archive) })
        app.windows.all.forEach { $0.peeks.archiveAll() }
        written = stores.flatMap { store in
            store.records.archive.compactMap { record in
                let previous = before[store.context]?[id: record.id]
                return previous == record ? nil : (store.context, record, previous)
            }
        }
    }

    func takeBack(in app: ApplicationScope) {
        let open = Set(app.windows.all.flatMap { $0.pages.peeks.values.map(\.id) })
        for entry in written where open.contains(entry.record.id.rawValue) {
            guard let store = app.stores.store(entry.context),
                store.records.archive[id: entry.record.id] == entry.record
            else { continue }
            _ = try? store.commit(entry.previous.map { .putArchive($0) } ?? .deleteArchived(entry.record.id))
        }
        written = []
    }
}
