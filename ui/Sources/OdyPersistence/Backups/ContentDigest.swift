import Foundation
import GRDB

enum ContentDigest {
    static func of(_ url: URL) throws -> String {
        var configuration = Configuration()
        configuration.readonly = true
        let queue = try DatabaseQueue(path: url.path, configuration: configuration)
        defer { try? queue.close() }
        return try queue.read { db in
            var hash = Chain()
            for pragma in ["application_id", "user_version"] {
                add(try DatabaseValue.fetchOne(db, sql: "PRAGMA \(pragma)") ?? .null, to: &hash)
            }
            let schema = try Row.fetchAll(
                db, sql: "SELECT type, name, tbl_name, sql FROM sqlite_master ORDER BY type, name")
            add(schema.count.databaseValue, to: &hash)
            for entry in schema { add(entry, to: &hash) }
            for entry in schema where entry["type"] == "table" {
                let table: String = entry["name"]
                let order = (1...max(1, try db.columns(in: table).count)).map(String.init).joined(separator: ", ")
                let rows = try Row.fetchCursor(
                    db, sql: "SELECT * FROM \(table.quotedDatabaseIdentifier) ORDER BY \(order)")
                add(table.databaseValue, to: &hash)
                var count = 0
                while let row = try rows.next() {
                    add(row, to: &hash)
                    count += 1
                }
                add(count.databaseValue, to: &hash)
            }
            return hash.end()
        }
    }

    private static func add(_ row: Row, to hash: inout Chain) {
        add(row.count.databaseValue, to: &hash)
        for value in row.databaseValues { add(value, to: &hash) }
    }

    private static func add(_ value: DatabaseValue, to hash: inout Chain) {
        switch value.storage {
        case .null: add(0, Data(), to: &hash)
        case .int64(let number): add(1, withUnsafeBytes(of: number.littleEndian) { Data($0) }, to: &hash)
        case .double(let number): add(2, withUnsafeBytes(of: number.bitPattern.littleEndian) { Data($0) }, to: &hash)
        case .string(let text): add(3, Data(text.utf8), to: &hash)
        case .blob(let data): add(4, data, to: &hash)
        }
    }

    private static func add(_ tag: UInt8, _ bytes: Data, to hash: inout Chain) {
        hash.add(Data([tag]))
        hash.add(withUnsafeBytes(of: UInt64(bytes.count).littleEndian) { Data($0) })
        hash.add(bytes)
    }

    private struct Chain {
        private var link = ""
        private var pending = Data()

        mutating func add(_ bytes: Data) {
            pending.append(bytes)
            if pending.count >= 1 << 20 { fold() }
        }

        mutating func end() -> String {
            fold()
            return link
        }

        private mutating func fold() {
            link = FileDigest.sha256(Data(link.utf8) + pending)
            pending.removeAll(keepingCapacity: true)
        }
    }
}
