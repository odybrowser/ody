import Foundation
import GRDB
import OdyApplication
import OdyIdentity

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
        let state = try WindowStateRows(in: db)
        var open: [SavedWindow] = []
        var closed: [ClosedWindow] = []
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window") {
            let id: String = row["id"]
            guard let kind = WindowKind(rawValue: row["kind"]), !kind.isPrivate else {
                throw StorageFault.invalid("window kind")
            }
            var window = SavedWindow(
                id: try WindowID(stored: id), kind: kind, shownSpace: try .optional(row["shown_space"]),
                selection: selections[id] ?? [:])
            window.expandedFolders = state.expanded[id] ?? []
            window.collapsedPinned = state.collapsed[id] ?? []
            window.recency = state.recency[id] ?? [:]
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

private struct WindowStateRows {
    var expanded: [String: Set<FolderID>] = [:]
    var collapsed: [String: Set<SpaceID>] = [:]
    var recency: [String: [ContentID: SavedWindow.Recency]] = [:]

    init(in db: Database) throws {
        guard try db.tableExists("window_recency") else { return }
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window_folder") {
            expanded[row["window"], default: []].insert(try FolderID(stored: row["folder"]))
        }
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window_collapsed") {
            collapsed[row["window"], default: []].insert(try SpaceID(stored: row["space"]))
        }
        for row in try Row.fetchAll(db, sql: "SELECT * FROM window_recency") {
            recency[row["window"], default: [:]][try ContentID(stored: row["content"])] = SavedWindow.Recency(
                activeAt: (row["active_at"] as Double?).map(Date.init(stored:)),
                createdAt: (row["created_at"] as Double?).map(Date.init(stored:)))
        }
    }
}
