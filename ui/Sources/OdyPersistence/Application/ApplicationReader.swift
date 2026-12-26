import Foundation
import GRDB
import OdyApplication
import OdyDomain

enum ApplicationReader {
    static func records(in db: Database) throws -> ApplicationRecords {
        let directory = try Row.fetchAll(db, sql: "SELECT * FROM space_reference ORDER BY position").map { row in
            SpaceReference(
                context: ContextID(profile: try ProfileID(stored: row["profile"]), mode: .regular),
                space: try SpaceID(stored: row["space"]))
        }
        var selections: [String: [SpaceID: SavedWindow.Selected]] = [:]
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window_selection") {
            selections[row["window"], default: [:]][try SpaceID(stored: row["space"])] = SavedWindow.Selected(
                tab: try TabID(stored: row["tab"]), focus: try .optional(row["focus"]))
        }
        var open: [SavedWindow] = []
        var closed: [ClosedWindow] = []
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window") {
            let id: String = row["id"]
            guard let kind = WindowKind(rawValue: row["kind"]), !kind.isPrivate else {
                throw StorageFault.invalid("window kind")
            }
            let window = SavedWindow(
                id: try WindowID(stored: id), kind: kind, shownSpace: try .optional(row["shown_space"]),
                selection: selections[id] ?? [:])
            if let closedAt = row["closed_at"] as Double? {
                closed.append(ClosedWindow(window: window, closedAt: Date(stored: closedAt)))
            } else {
                open.append(window)
            }
        }
        let lastSpace: String? = try MetaTable.value("last_space", in: db)
        let generation: Int64? = try MetaTable.value("session_generation", in: db)
        return ApplicationRecords(
            directory: directory, windows: open, closed: closed, lastSpace: try .optional(lastSpace),
            sessionGeneration: UInt64(clamping: generation ?? 0))
    }
}
