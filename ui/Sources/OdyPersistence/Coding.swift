import Foundation
import GRDB
import OdyDomain
import OdyIdentity

extension Identifier {
    var stored: String { rawValue.uuidString }

    init(stored: String) throws {
        guard let value = UUID(uuidString: stored) else { throw StorageFault.invalid("identifier \(stored)") }
        self.init(value)
    }

    static func optional(_ stored: String?) throws -> Identifier? {
        try stored.map { try Identifier(stored: $0) }
    }
}

extension Date {
    var stored: Double { timeIntervalSinceReferenceDate }

    init(stored: Double) { self.init(timeIntervalSinceReferenceDate: stored) }
}

extension ItemID {
    var storedKind: String {
        switch self {
        case .tab: "tab"
        case .folder: "folder"
        }
    }

    var storedID: String {
        switch self {
        case .tab(let id): id.stored
        case .folder(let id): id.stored
        }
    }

    init(kind: String, stored: String) throws {
        switch kind {
        case "tab": self = .tab(try TabID(stored: stored))
        case "folder": self = .folder(try FolderID(stored: stored))
        default: throw StorageFault.invalid("item kind \(kind)")
        }
    }
}

extension ParentID {
    var storedKey: String {
        switch self {
        case .container(.favorites(let space)): "favorites:\(space.stored)"
        case .container(.pinned(let space)): "pinned:\(space.stored)"
        case .container(.ordinary(let space, let window)): "ordinary:\(space.stored):\(window.stored)"
        case .folder(let id): "folder:\(id.stored)"
        }
    }

    init(storedKey: String) throws {
        let parts = storedKey.split(separator: ":").map(String.init)
        switch (parts.first, parts.count) {
        case ("favorites", 2): self = .container(.favorites(try SpaceID(stored: parts[1])))
        case ("pinned", 2): self = .container(.pinned(try SpaceID(stored: parts[1])))
        case ("ordinary", 3):
            self = .container(.ordinary(try SpaceID(stored: parts[1]), try WindowID(stored: parts[2])))
        case ("folder", 2): self = .folder(try FolderID(stored: parts[1]))
        default: throw StorageFault.invalid("parent \(storedKey)")
        }
    }
}

enum MetaTable {
    static func value<Value: DatabaseValueConvertible>(_ key: String, in db: Database) throws -> Value? {
        try Value.fetchOne(db, sql: "SELECT value FROM meta WHERE key = ?", arguments: [key])
    }

    static func set(_ key: String, to value: (any DatabaseValueConvertible)?, in db: Database) throws {
        try db.execute(
            sql: "INSERT INTO meta (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            arguments: [key, value])
    }

    static func revision(in db: Database) throws -> UInt64 {
        UInt64(clamping: try value("revision", in: db) ?? Int64(0))
    }

    static func advance(to revisions: ClosedRange<UInt64>, in db: Database) throws {
        let stored = try revision(in: db)
        guard stored + 1 == revisions.lowerBound else {
            throw StorageFault.revisionGap(stored: stored, first: revisions.lowerBound)
        }
        try set("revision", to: Int64(clamping: revisions.upperBound), in: db)
    }
}
