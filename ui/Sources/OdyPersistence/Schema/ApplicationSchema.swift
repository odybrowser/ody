import GRDB

enum ApplicationSchema {
    static let version = 2
    static let applicationID: Int32 = 0x4F64_7941

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(
                sql: """
                    CREATE TABLE meta (key TEXT PRIMARY KEY NOT NULL, value) WITHOUT ROWID;
                    CREATE TABLE space_reference (
                        position INTEGER PRIMARY KEY NOT NULL, profile TEXT NOT NULL, space TEXT NOT NULL UNIQUE
                    ) WITHOUT ROWID;
                    CREATE TABLE window (
                        id TEXT PRIMARY KEY NOT NULL, kind TEXT NOT NULL, shown_space TEXT, closed_at REAL
                    ) WITHOUT ROWID;
                    CREATE TABLE window_selection (
                        window TEXT NOT NULL REFERENCES window(id) ON DELETE CASCADE, space TEXT NOT NULL,
                        tab TEXT NOT NULL, focus TEXT, PRIMARY KEY (window, space)
                    ) WITHOUT ROWID;
                    CREATE TABLE legacy_import (
                        id INTEGER PRIMARY KEY AUTOINCREMENT, importer_version INTEGER NOT NULL,
                        imported_at REAL NOT NULL, record BLOB NOT NULL
                    );
                    CREATE TABLE legacy_mapping (
                        source_kind TEXT NOT NULL, source TEXT NOT NULL, scope TEXT NOT NULL,
                        target_kind TEXT NOT NULL, target TEXT NOT NULL, profile TEXT, disposition TEXT NOT NULL,
                        PRIMARY KEY (source_kind, source, scope, target_kind)
                    ) WITHOUT ROWID;
                    CREATE TABLE legacy_attribute (
                        source TEXT NOT NULL, name TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY (source, name)
                    ) WITHOUT ROWID;
                    CREATE TABLE legacy_unplaced (
                        source TEXT NOT NULL, kind TEXT NOT NULL, reason TEXT NOT NULL, payload TEXT NOT NULL,
                        PRIMARY KEY (source, kind)
                    ) WITHOUT ROWID;
                    PRAGMA user_version = 1;
                    """)
        }
        migrator.registerMigration("v2") { db in
            try db.execute(
                sql: """
                    CREATE TABLE window_folder (
                        window TEXT NOT NULL REFERENCES window(id) ON DELETE CASCADE, folder TEXT NOT NULL,
                        PRIMARY KEY (window, folder)
                    ) WITHOUT ROWID;
                    CREATE TABLE window_collapsed (
                        window TEXT NOT NULL REFERENCES window(id) ON DELETE CASCADE, space TEXT NOT NULL,
                        PRIMARY KEY (window, space)
                    ) WITHOUT ROWID;
                    CREATE TABLE window_recency (
                        window TEXT NOT NULL REFERENCES window(id) ON DELETE CASCADE, content TEXT NOT NULL,
                        active_at REAL, created_at REAL, PRIMARY KEY (window, content)
                    ) WITHOUT ROWID;
                    PRAGMA user_version = 2;
                    """)
        }
        return migrator
    }
}
