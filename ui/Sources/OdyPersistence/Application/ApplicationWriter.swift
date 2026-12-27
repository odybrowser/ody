import Foundation
import GRDB
import OdyApplication
import OdyIdentity

enum ApplicationWriter {
    static func apply(_ mutation: ApplicationMutation, to db: Database) throws {
        switch mutation {
        case .putDirectory(let references):
            try db.execute(sql: "DELETE FROM space_reference")
            for (position, reference) in references.enumerated() {
                guard !reference.context.isPrivate else { throw StorageFault.unsupported("private reference") }
                try db.execute(
                    sql: "INSERT INTO space_reference (position, profile, space) VALUES (?, ?, ?)",
                    arguments: [position, reference.context.profile.stored, reference.space.stored])
            }
        case .putWindow(let window, let closedAt): try put(window, closedAt: closedAt, in: db)
        case .deleteWindow(let id):
            try db.execute(sql: "DELETE FROM window WHERE id = ?", arguments: [id.stored])
        case .putLastSpace(let space): try MetaTable.set("last_space", to: space?.stored, in: db)
        case .putSessionGeneration(let generation):
            try MetaTable.set("session_generation", to: Int64(clamping: generation), in: db)
        }
    }

    private static func put(_ window: SavedWindow, closedAt: Date?, in db: Database) throws {
        guard !window.kind.isPrivate else { throw StorageFault.unsupported("private window") }
        try db.execute(
            sql: """
                INSERT INTO window (id, kind, shown_space, closed_at) VALUES (?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET kind = excluded.kind, shown_space = excluded.shown_space,
                    closed_at = excluded.closed_at
                """,
            arguments: [window.id.stored, window.kind.rawValue, window.shownSpace?.stored, closedAt?.stored])
        try db.execute(sql: "DELETE FROM window_selection WHERE window = ?", arguments: [window.id.stored])
        for (space, selected) in window.selection {
            try db.execute(
                sql: "INSERT INTO window_selection (window, space, tab, focus) VALUES (?, ?, ?, ?)",
                arguments: [window.id.stored, space.stored, selected.tab.stored, selected.focus?.stored])
        }
        try putState(of: window, in: db)
    }

    private static func putState(of window: SavedWindow, in db: Database) throws {
        for table in ["window_folder", "window_collapsed", "window_recency"] {
            try db.execute(sql: "DELETE FROM \(table) WHERE window = ?", arguments: [window.id.stored])
        }
        for folder in window.expandedFolders {
            try db.execute(
                sql: "INSERT INTO window_folder (window, folder) VALUES (?, ?)",
                arguments: [window.id.stored, folder.stored])
        }
        for space in window.collapsedPinned {
            try db.execute(
                sql: "INSERT INTO window_collapsed (window, space) VALUES (?, ?)",
                arguments: [window.id.stored, space.stored])
        }
        for (content, recency) in window.recency {
            try db.execute(
                sql: "INSERT INTO window_recency (window, content, active_at, created_at) VALUES (?, ?, ?, ?)",
                arguments: [window.id.stored, content.stored, recency.activeAt?.stored, recency.createdAt?.stored])
        }
    }
}
