import Foundation
import GRDB
import OdyDomain
import OdyIdentity

enum ContextWriter {
    static func apply(_ mutation: RecordMutation, to db: Database) throws {
        switch mutation {
        case .putSpace(let space): try put(space, in: db)
        case .putWindow(let window):
            try db.execute(sql: "INSERT OR IGNORE INTO window (id) VALUES (?)", arguments: [window.stored])
        case .putFolder(let folder):
            let choices = try folder.choices.map {
                String(decoding: try StoredChoices.encoder.encode($0), as: UTF8.self)
            }
            try db.execute(
                sql: """
                    INSERT INTO folder (id, title, icon, management, choices) VALUES (?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET title = excluded.title, icon = excluded.icon,
                        management = excluded.management, choices = excluded.choices
                    """,
                arguments: [folder.id.stored, folder.title, folder.icon, folder.management?.rawValue, choices])
        case .putTab(let tab): try put(tab, in: db)
        case .putMembership(let parent, let items): try put(items, under: parent, in: db)
        case .putArchive(let record): try put(record, in: db)
        case .putTransfer(let record): try put(record, in: db)
        case .deleteArchive(let id):
            try db.execute(sql: "DELETE FROM archive WHERE id = ?", arguments: [id.stored])
        case .deleteTransfer(let id):
            try db.execute(sql: "DELETE FROM transfer WHERE id = ?", arguments: [id.stored])
        case .deleteMembership(let parent):
            try db.execute(sql: "DELETE FROM parent WHERE key = ?", arguments: [parent.storedKey])
        case .deleteTab(let id): try db.execute(sql: "DELETE FROM tab WHERE id = ?", arguments: [id.stored])
        case .deleteFolder(let id): try db.execute(sql: "DELETE FROM folder WHERE id = ?", arguments: [id.stored])
        case .deleteWindow(let id): try db.execute(sql: "DELETE FROM window WHERE id = ?", arguments: [id.stored])
        case .deleteSpace(let id): try db.execute(sql: "DELETE FROM space WHERE id = ?", arguments: [id.stored])
        }
    }

    private static func put(_ space: Space, in db: Database) throws {
        let scope: (String, String?)
        switch space.scope {
        case .shared: scope = ("shared", nil)
        case .window(let window, .standalone): scope = ("standalone", window.stored)
        case .window(let window, .little): scope = ("little", window.stored)
        case .window(_, .incognito): throw StorageFault.unsupported("incognito space")
        }
        let theme = try space.theme.map { String(decoding: try StoredTheme.encoder.encode($0), as: UTF8.self) }
        try db.execute(
            sql: """
                INSERT INTO space (id, name, icon, scope, scope_window, theme) VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET name = excluded.name, icon = excluded.icon, scope = excluded.scope,
                    scope_window = excluded.scope_window, theme = excluded.theme
                """, arguments: [space.id.stored, space.name, space.icon, scope.0, scope.1, theme])
    }

    private static func put(_ tab: Tab, in db: Database) throws {
        try db.execute(
            sql: """
                INSERT INTO tab (id, custom_title, icon, created_at, viewed_at, live_link, orientation)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET custom_title = excluded.custom_title, icon = excluded.icon,
                    created_at = excluded.created_at, viewed_at = excluded.viewed_at,
                    live_link = excluded.live_link, orientation = excluded.orientation
                """,
            arguments: [
                tab.id.stored, tab.customTitle, tab.icon, tab.createdAt?.stored, tab.viewedAt?.stored,
                tab.liveLink?.absoluteString, tab.layout?.orientation.rawValue,
            ])
        try db.execute(sql: "DELETE FROM content WHERE tab = ?", arguments: [tab.id.stored])
        for (position, content) in tab.contents.enumerated() {
            try db.execute(
                sql: """
                    INSERT OR REPLACE INTO content (
                        id, tab, position, address, title, mute, proportion, session, session_window,
                        session_generation, opener, shown_before_creation
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                arguments: [
                    content.id.stored, tab.id.stored, position, content.address?.absoluteString, content.title,
                    content.mute?.rawValue, tab.layout?.proportions[content.id], content.session?.session.rawValue,
                    content.session?.window?.stored, content.session.map { Int64(clamping: $0.generation) },
                    content.opener?.stored, content.shownBeforeCreation?.stored,
                ])
        }
    }

    private static func put(_ items: [ItemID], under parent: ParentID, in db: Database) throws {
        let key = parent.storedKey
        try db.execute(sql: "INSERT OR IGNORE INTO parent (key) VALUES (?)", arguments: [key])
        try db.execute(sql: "DELETE FROM membership WHERE parent = ?", arguments: [key])
        for (position, item) in items.enumerated() {
            try db.execute(
                sql: "DELETE FROM membership WHERE kind = ? AND item = ?",
                arguments: [item.storedKind, item.storedID])
            try db.execute(
                sql: "INSERT INTO membership (parent, position, kind, item) VALUES (?, ?, ?, ?)",
                arguments: [key, position, item.storedKind, item.storedID])
        }
    }

    private static func put(_ record: ArchiveRecord, in db: Database) throws {
        guard record.content.session == nil else { throw StorageFault.unsupported("archived session link") }
        let origin: (String?, String?)
        switch record.origin {
        case .space(let space): origin = ("space", space.stored)
        case .standalone: origin = ("standalone", nil)
        case .little: origin = ("little", nil)
        case nil: origin = (nil, nil)
        }
        try db.execute(sql: "DELETE FROM archive WHERE id = ?", arguments: [record.id.stored])
        try db.execute(
            sql: """
                INSERT INTO archive (
                    id, address, title, mute, opener, shown_before_creation, custom_title, origin, origin_space,
                    archived_at, reason
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
            arguments: [
                record.id.stored, record.content.address?.absoluteString, record.content.title,
                record.content.mute?.rawValue, record.content.opener?.stored,
                record.content.shownBeforeCreation?.stored, record.customTitle, origin.0, origin.1,
                record.archivedAt.stored, record.reason.rawValue,
            ])
    }

    private static func put(_ record: TransferRecord, in db: Database) throws {
        let payload = try JSONEncoder().encode(record)
        try db.execute(
            sql: """
                INSERT INTO transfer (id, role, peer, phase, started_at, payload) VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET role = excluded.role, peer = excluded.peer, phase = excluded.phase,
                    started_at = excluded.started_at, payload = excluded.payload
                """,
            arguments: [
                record.id.stored, record.role.rawValue, record.peer.stored, record.phase.rawValue,
                record.startedAt.stored, payload,
            ])
    }
}
