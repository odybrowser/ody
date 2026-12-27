import GRDB

enum ContextSchema {
    static let version = 3
    static let applicationID: Int32 = 0x4F64_7943

    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.execute(
                sql: """
                    CREATE TABLE meta (key TEXT PRIMARY KEY NOT NULL, value) WITHOUT ROWID;
                    CREATE TABLE space (
                        id TEXT PRIMARY KEY NOT NULL, name TEXT NOT NULL, icon TEXT, scope TEXT NOT NULL,
                        scope_window TEXT
                    ) WITHOUT ROWID;
                    CREATE TABLE window (id TEXT PRIMARY KEY NOT NULL) WITHOUT ROWID;
                    CREATE TABLE folder (
                        id TEXT PRIMARY KEY NOT NULL, title TEXT NOT NULL, icon TEXT, management TEXT
                    ) WITHOUT ROWID;
                    CREATE TABLE tab (
                        id TEXT PRIMARY KEY NOT NULL, custom_title TEXT, icon TEXT, created_at REAL,
                        viewed_at REAL, live_link TEXT, orientation TEXT
                    ) WITHOUT ROWID;
                    CREATE TABLE content (
                        id TEXT PRIMARY KEY NOT NULL, tab TEXT NOT NULL REFERENCES tab(id) ON DELETE CASCADE,
                        position INTEGER NOT NULL, address TEXT, title TEXT NOT NULL, mute TEXT, proportion REAL,
                        session INTEGER, session_window TEXT, session_generation INTEGER, opener TEXT,
                        shown_before_creation TEXT
                    ) WITHOUT ROWID;
                    CREATE INDEX content_by_tab ON content (tab, position);
                    CREATE TABLE parent (key TEXT PRIMARY KEY NOT NULL) WITHOUT ROWID;
                    CREATE TABLE membership (
                        parent TEXT NOT NULL REFERENCES parent(key) ON DELETE CASCADE, position INTEGER NOT NULL,
                        kind TEXT NOT NULL, item TEXT NOT NULL, PRIMARY KEY (parent, position),
                        UNIQUE (kind, item)
                    ) WITHOUT ROWID;
                    CREATE TABLE archive (
                        sequence INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT NOT NULL UNIQUE, address TEXT,
                        title TEXT NOT NULL, mute TEXT, opener TEXT, shown_before_creation TEXT, custom_title TEXT,
                        origin TEXT, origin_space TEXT, archived_at REAL NOT NULL, reason TEXT NOT NULL
                    );
                    CREATE TABLE transfer (
                        id TEXT PRIMARY KEY NOT NULL, role TEXT NOT NULL, peer TEXT NOT NULL, phase TEXT NOT NULL,
                        started_at REAL NOT NULL, payload BLOB NOT NULL
                    ) WITHOUT ROWID;
                    PRAGMA user_version = 1;
                    """)
        }
        migrator.registerMigration("v2") { db in
            try db.execute(
                sql: """
                    ALTER TABLE space ADD COLUMN theme TEXT;
                    PRAGMA user_version = 2;
                    """)
        }
        migrator.registerMigration("v3") { db in
            try db.execute(
                sql: """
                    ALTER TABLE folder ADD COLUMN choices TEXT;
                    PRAGMA user_version = 3;
                    """)
        }
        return migrator
    }
}
