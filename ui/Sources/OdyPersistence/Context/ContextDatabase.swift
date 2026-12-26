import Foundation
import GRDB
import OdyApplication
import OdyDomain

package final class ContextDatabase: ContextStorage, Sendable {
    package let context: ContextID
    package let url: URL
    let queue: DatabaseQueue

    private init(context: ContextID, url: URL, queue: DatabaseQueue) {
        self.context = context
        self.url = url
        self.queue = queue
    }

    package static func create(at url: URL, context: ContextID) throws -> ContextDatabase {
        guard !context.isPrivate else { throw StorageFault.unsupported("private context") }
        let queue = try DatabaseOpening.create(.context, at: url)
        try queue.write { db in
            try MetaTable.set("profile", to: context.profile.stored, in: db)
            try MetaTable.set("mode", to: context.mode.rawValue, in: db)
            try MetaTable.set("revision", to: Int64(0), in: db)
        }
        return ContextDatabase(context: context, url: url, queue: queue)
    }

    package static func open(
        at url: URL, expecting profile: ProfileID, readonly: Bool = false
    ) throws -> ContextDatabase {
        let queue = try DatabaseOpening.open(.context, at: url, readonly: readonly)
        let context = ContextID(profile: profile, mode: .regular)
        try queue.read { db in
            let stored: String? = try MetaTable.value("profile", in: db)
            let mode: String? = try MetaTable.value("mode", in: db)
            guard stored == profile.stored, mode == BrowsingMode.regular.rawValue else {
                throw StorageFault.wrongIdentity("profile \(stored ?? "none")")
            }
        }
        return ContextDatabase(context: context, url: url, queue: queue)
    }

    package var name: String { context.profile.stored }

    package func revision() throws -> Revision {
        try queue.read { try MetaTable.revision(in: $0) }
    }

    package func write(_ batch: ContextBatch) throws {
        let name = name
        try queue.write { db in
            try FaultProbe.shared.prepare(name, db)
            try MetaTable.advance(to: batch.revisions, in: db)
            for mutation in batch.mutations { try ContextWriter.apply(mutation, to: db) }
            try FaultProbe.shared.check(name)
        }
    }

    package func load() throws -> (records: ContextRecords, revision: Revision) {
        let context = context
        return try queue.read { db in
            (try ContextReader.records(of: context, in: db), try MetaTable.revision(in: db))
        }
    }

    package func counts() throws -> [String: Int] {
        try queue.read { db in
            var counts: [String: Int] = [:]
            for table in ["space", "window", "folder", "tab", "content", "membership", "archive", "transfer"] {
                counts[table] = try Int.fetchOne(db, sql: "SELECT COUNT(*) FROM \(table)") ?? 0
            }
            return counts
        }
    }

    package func copy(to destination: URL) throws {
        try queue.vacuum(into: destination.path)
    }

    package func clearSessions() throws {
        try queue.write { db in
            try db.execute(
                sql: "UPDATE content SET session = NULL, session_window = NULL, session_generation = NULL")
        }
    }

    package func close() throws {
        try queue.close()
    }
}
