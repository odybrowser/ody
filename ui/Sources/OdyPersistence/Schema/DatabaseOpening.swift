import Foundation
import GRDB

enum DatabaseKind: Sendable {
    case application
    case context

    var applicationID: Int32 {
        switch self {
        case .application: ApplicationSchema.applicationID
        case .context: ContextSchema.applicationID
        }
    }

    var version: Int {
        switch self {
        case .application: ApplicationSchema.version
        case .context: ContextSchema.version
        }
    }

    var migrator: DatabaseMigrator {
        switch self {
        case .application: ApplicationSchema.migrator
        case .context: ContextSchema.migrator
        }
    }
}

enum DatabaseOpening {
    static func create(_ kind: DatabaseKind, at url: URL) throws -> DatabaseQueue {
        guard !FileManager.default.fileExists(atPath: url.path) else {
            throw StorageFault.exists(url.lastPathComponent)
        }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        let queue = try DatabaseQueue(path: url.path, configuration: configuration(readonly: false))
        try queue.writeWithoutTransaction { db in
            try db.execute(sql: "PRAGMA application_id = \(kind.applicationID)")
        }
        try kind.migrator.migrate(queue)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return queue
    }

    static func open(_ kind: DatabaseKind, at url: URL, readonly: Bool = false) throws -> DatabaseQueue {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw StorageFault.missing(url.lastPathComponent)
        }
        do {
            let queue = try DatabaseQueue(path: url.path, configuration: configuration(readonly: readonly))
            try queue.read { db in
                let identity = try Int32.fetchOne(db, sql: "PRAGMA application_id") ?? 0
                guard identity == kind.applicationID else {
                    throw StorageFault.wrongIdentity("application_id \(identity)")
                }
                let version = try Int.fetchOne(db, sql: "PRAGMA user_version") ?? 0
                guard version <= kind.version, try !kind.migrator.hasBeenSuperseded(db) else {
                    throw StorageFault.newerSchema(version)
                }
                let check = try String.fetchAll(db, sql: "PRAGMA quick_check")
                guard check == ["ok"] else { throw StorageFault.corrupt(check.first ?? "quick_check") }
            }
            if !readonly { try kind.migrator.migrate(queue) }
            return queue
        } catch let fault as StorageFault {
            throw fault
        } catch let error as DatabaseError
            where error.resultCode == .SQLITE_NOTADB || error.resultCode == .SQLITE_CORRUPT
        {
            throw StorageFault.corrupt(error.resultCode.description)
        } catch {
            throw StorageFault.unreadable("\(error)")
        }
    }

    private static func configuration(readonly: Bool) -> Configuration {
        var configuration = Configuration()
        configuration.readonly = readonly
        configuration.prepareDatabase { db in
            try db.execute(sql: "PRAGMA synchronous = FULL")
        }
        return configuration
    }
}
