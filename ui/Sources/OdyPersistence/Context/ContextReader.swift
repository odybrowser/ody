import Foundation
import GRDB
import IdentifiedCollections
import OdyDomain
import OdyIdentity

enum ContextReader {
    static func records(of context: ContextID, in db: Database) throws -> ContextRecords {
        let spaces = try Row.fetchAll(db, sql: "SELECT * FROM space").map(space)
        let windows = try String.fetchAll(db, sql: "SELECT id FROM window").map { try WindowID(stored: $0) }
        let folders = try Row.fetchAll(db, sql: "SELECT * FROM folder").map(folder)
        var membership: [ParentID: [ItemID]] = [:]
        for key in try String.fetchAll(db, sql: "SELECT key FROM parent") {
            membership[try ParentID(storedKey: key)] = []
        }
        for row in try Row.fetchAll(db, sql: "SELECT * FROM membership ORDER BY parent, position") {
            membership[try ParentID(storedKey: row["parent"]), default: []].append(
                try ItemID(kind: row["kind"], stored: row["item"]))
        }
        let archive = try Row.fetchAll(db, sql: "SELECT * FROM archive ORDER BY sequence").map(archived)
        let transfers = try Data.fetchAll(db, sql: "SELECT payload FROM transfer").map { payload in
            do {
                return try JSONDecoder().decode(TransferRecord.self, from: payload)
            } catch {
                throw StorageFault.invalid("transfer payload")
            }
        }
        do {
            return try ContextRecords(
                context: context, spaces: spaces, windows: Set(windows), membership: membership, folders: folders,
                tabs: try tabs(in: db), archive: archive, transfers: transfers)
        } catch let violation as InvariantViolation {
            throw StorageFault.invalid("\(violation.rule.rawValue) \(violation.subject)")
        }
    }

    private static func space(_ row: Row) throws -> Space {
        let window: WindowID? = try .optional(row["scope_window"])
        let scope: Space.Scope
        switch (row["scope"] as String, window) {
        case ("shared", nil): scope = .shared
        case ("standalone", let window?): scope = .window(window, .standalone)
        case ("little", let window?): scope = .window(window, .little)
        case (let other, _): throw StorageFault.invalid("space scope \(other)")
        }
        return Space(
            id: try SpaceID(stored: row["id"]), name: row["name"], icon: row["icon"],
            theme: try StoredTheme.theme(in: row), scope: scope)
    }

    private static func folder(_ row: Row) throws -> Folder {
        let management = (row["management"] as String?).map { FolderManagement(rawValue: $0) }
        if case .some(nil) = management { throw StorageFault.invalid("folder management") }
        return Folder(
            id: try FolderID(stored: row["id"]), title: row["title"], icon: row["icon"],
            management: management.flatMap { $0 }, choices: try StoredChoices.choices(in: row))
    }

    private static func tabs(in db: Database) throws -> [Tab] {
        var contents: [String: [(Content, Double?)]] = [:]
        for row in try Row.fetchAll(db, sql: "SELECT * FROM content ORDER BY tab, position") {
            contents[row["tab"], default: []].append((try content(row), row["proportion"]))
        }
        return try Row.fetchAll(db, sql: "SELECT * FROM tab").map { row in
            let id: String = row["id"]
            let held = contents[id] ?? []
            var layout: TabLayout?
            if let orientation = row["orientation"] as String? {
                guard let orientation = TabLayout.Orientation(rawValue: orientation) else {
                    throw StorageFault.invalid("orientation \(orientation)")
                }
                layout = TabLayout(
                    orientation: orientation,
                    proportions: Dictionary(
                        uniqueKeysWithValues: held.compactMap { entry in entry.1.map { (entry.0.id, $0) } }))
            }
            return Tab(
                id: try TabID(stored: id), contents: IdentifiedArray(uniqueElements: held.map(\.0)),
                layout: layout, customTitle: row["custom_title"], icon: row["icon"],
                createdAt: (row["created_at"] as Double?).map(Date.init(stored:)),
                viewedAt: (row["viewed_at"] as Double?).map(Date.init(stored:)),
                liveLink: (row["live_link"] as String?).flatMap(URL.init(string:)))
        }
    }

    private static func content(_ row: Row) throws -> Content {
        var session: SessionLink?
        if let value = row["session"] as Int32? {
            session = SessionLink(
                session: TabSessionID(rawValue: value), window: try .optional(row["session_window"]),
                generation: UInt64(clamping: (row["session_generation"] as Int64?) ?? 0))
        }
        return Content(
            id: try ContentID(stored: row["id"]), address: (row["address"] as String?).flatMap(URL.init(string:)),
            title: row["title"], mute: try mute(row["mute"]), session: session,
            opener: try .optional(row["opener"]), shownBeforeCreation: try .optional(row["shown_before_creation"]))
    }

    private static func archived(_ row: Row) throws -> ArchiveRecord {
        let origin: ArchiveRecord.Origin?
        switch (row["origin"] as String?, row["origin_space"] as String?) {
        case ("space", let space?): origin = .space(try SpaceID(stored: space))
        case ("standalone", _): origin = .standalone
        case ("little", _): origin = .little
        case (nil, _): origin = nil
        case (let other?, _): throw StorageFault.invalid("archive origin \(other)")
        }
        guard let reason = ArchiveRecord.Reason(rawValue: row["reason"]) else {
            throw StorageFault.invalid("archive reason")
        }
        let content = Content(
            id: try ContentID(stored: row["id"]), address: (row["address"] as String?).flatMap(URL.init(string:)),
            title: row["title"], mute: try mute(row["mute"]), opener: try .optional(row["opener"]),
            shownBeforeCreation: try .optional(row["shown_before_creation"]))
        return ArchiveRecord(
            content: content, customTitle: row["custom_title"], origin: origin,
            archivedAt: Date(stored: row["archived_at"]), reason: reason)
    }

    private static func mute(_ stored: String?) throws -> MuteSetting? {
        guard let stored else { return nil }
        guard let mute = MuteSetting(rawValue: stored) else { throw StorageFault.invalid("mute \(stored)") }
        return mute
    }
}
