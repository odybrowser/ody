import Foundation
import GRDB

extension ApplicationDatabase {
    package func recordImport(_ contents: LegacyImportContents) throws {
        let record = try JSONEncoder().encode(contents.record)
        try queue.write { db in
            try db.execute(
                sql: "INSERT INTO legacy_import (importer_version, imported_at, record) VALUES (?, ?, ?)",
                arguments: [contents.record.importerVersion, contents.record.importedAt.stored, record])
            for mapping in contents.mappings {
                try db.execute(
                    sql: """
                        INSERT INTO legacy_mapping (
                            source_kind, source, scope, target_kind, target, profile, disposition
                        ) VALUES (?, ?, ?, ?, ?, ?, ?)
                        """,
                    arguments: [
                        mapping.sourceKind, mapping.source.uuidString, mapping.scope?.uuidString ?? "",
                        mapping.targetKind, mapping.target.uuidString, mapping.profile?.uuidString,
                        mapping.disposition,
                    ])
            }
            for attribute in contents.attributes {
                try db.execute(
                    sql: "INSERT INTO legacy_attribute (source, name, value) VALUES (?, ?, ?)",
                    arguments: [attribute.source.uuidString, attribute.name, attribute.value])
            }
            for entry in contents.unplaced {
                try db.execute(
                    sql: "INSERT INTO legacy_unplaced (source, kind, reason, payload) VALUES (?, ?, ?, ?)",
                    arguments: [entry.source.uuidString, entry.kind, entry.reason, entry.payload])
            }
        }
    }

    package func lastImport() throws -> LegacyImportContents? {
        try queue.read { db in
            guard
                let data = try Data.fetchOne(db, sql: "SELECT record FROM legacy_import ORDER BY id DESC LIMIT 1")
            else { return nil }
            let mappings = try Row.fetchAll(
                db, sql: "SELECT * FROM legacy_mapping ORDER BY source_kind, source, scope, target_kind"
            ).compactMap { row -> LegacyMapping? in
                guard let source = UUID(uuidString: row["source"]), let target = UUID(uuidString: row["target"])
                else { return nil }
                return LegacyMapping(
                    sourceKind: row["source_kind"], source: source, scope: UUID(uuidString: row["scope"]),
                    targetKind: row["target_kind"], target: target,
                    profile: (row["profile"] as String?).flatMap(UUID.init(uuidString:)),
                    disposition: row["disposition"])
            }
            let attributes = try Row.fetchAll(db, sql: "SELECT * FROM legacy_attribute ORDER BY source, name")
                .compactMap { row in
                    UUID(uuidString: row["source"]).map {
                        LegacyAttribute(source: $0, name: row["name"], value: row["value"])
                    }
                }
            let unplaced = try Row.fetchAll(db, sql: "SELECT * FROM legacy_unplaced ORDER BY source, kind")
                .compactMap { row in
                    UUID(uuidString: row["source"]).map {
                        LegacyUnplaced(source: $0, kind: row["kind"], reason: row["reason"], payload: row["payload"])
                    }
                }
            return LegacyImportContents(
                record: try JSONDecoder().decode(LegacyImportRecord.self, from: data), mappings: mappings,
                attributes: attributes, unplaced: unplaced)
        }
    }
}
