import Foundation
import GRDB
import OdyApplication
import OdyDomain

package final class ApplicationDatabase: ApplicationStorage, Sendable {
    package static let name = "application"

    package let url: URL
    let queue: DatabaseQueue

    private init(url: URL, queue: DatabaseQueue) {
        self.url = url
        self.queue = queue
    }

    package static func create(at url: URL) throws -> ApplicationDatabase {
        let queue = try DatabaseOpening.create(.application, at: url)
        try queue.write { try MetaTable.set("revision", to: Int64(0), in: $0) }
        return ApplicationDatabase(url: url, queue: queue)
    }

    package static func open(at url: URL, readonly: Bool = false) throws -> ApplicationDatabase {
        ApplicationDatabase(url: url, queue: try DatabaseOpening.open(.application, at: url, readonly: readonly))
    }

    package func revision() throws -> Revision {
        try queue.read { try MetaTable.revision(in: $0) }
    }

    package func write(_ batch: ApplicationBatch) throws {
        try queue.write { db in
            try FaultProbe.shared.prepare(Self.name, db)
            try MetaTable.advance(to: batch.revisions, in: db)
            for mutation in batch.mutations { try ApplicationWriter.apply(mutation, to: db) }
            try FaultProbe.shared.check(Self.name)
        }
    }

    package func load() throws -> (records: ApplicationRecords, revision: Revision) {
        try queue.read { db in (try ApplicationReader.records(in: db), try MetaTable.revision(in: db)) }
    }

    package func counts() throws -> [String: Int] {
        try queue.read { db in
            var counts: [String: Int] = [:]
            for table in ["space_reference", "window", "window_selection", "legacy_mapping", "legacy_unplaced"] {
                counts[table] = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table)") ?? 0
            }
            return counts
        }
    }

    package func copy(to destination: URL) throws {
        try queue.vacuum(into: destination.path)
    }

    package func close() throws {
        try queue.close()
    }
}
