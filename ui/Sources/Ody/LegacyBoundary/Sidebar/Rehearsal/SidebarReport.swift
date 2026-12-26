#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct SidebarReport: Encodable {
        struct Row: Encodable, Equatable {
            let item: UUID
            let kind: String
            let depth: Int
            let title: String?
            let panes: [UUID]?
            var paneTitles: [String]?
            let flags: [String]
        }

        struct Space: Encodable {
            let space: SpaceID
            let legacy: [Row]
            let stored: [Row]?
            let sameOutline: Bool?
            let moved: Bool
        }

        struct Window: Encodable {
            let window: UUID
            let isPrivate: Bool
            let shownSpace: SpaceID?
            let picked: Int
            let rows: Int
            let spaces: [Space]
        }

        let label: String
        let windows: [Window]
        let checks: [String]
    }

    extension SidebarReport.Row {
        @MainActor
        init?(
            _ row: SidebarOutline.Row, in space: SpaceID, from queries: any SidebarQueries, icons: (ContentID) -> Bool
        ) {
            switch (row.kind, row.item) {
            case (.tab(let content), _):
                guard let state = queries.tab(content, in: space) else { return nil }
                let flags: [(String, Bool)] = [
                    ("current", state.isCurrent), ("selected", state.isSelected), ("picked", state.isMultiSelected),
                    ("pinned", state.isPinned), ("audible", state.isAudible), ("muted", state.isMuted),
                    ("renaming", state.wantsRename), ("favicon", icons(content)),
                ]
                self.init(
                    item: content.rawValue, kind: "tab", depth: row.depth, title: state.title, panes: nil,
                    flags: flags.filter(\.1).map(\.0))
            case (.split(let contents), .tab(let tab)):
                guard let state = queries.split(tab, in: space) else { return nil }
                let flags: [(String, Bool)] = [
                    ("selected", state.isSelected), ("pinned", state.isPinned), ("vertical", state.isVertical),
                    ("named", state.isNamed),
                ]
                self.init(
                    item: tab.rawValue, kind: "split", depth: row.depth, title: state.name,
                    panes: contents.map(\.rawValue), flags: flags.filter(\.1).map(\.0))
                paneTitles = state.panes.map(\.title)
            case (.folder(let isExpanded, let isPeeked), .folder(let folder)):
                guard let state = queries.folder(folder, in: space) else { return nil }
                let flags: [(String, Bool)] = [
                    ("expanded", isExpanded), ("peeked", isPeeked), ("picked", state.isMultiSelected),
                    ("managed", state.isManaged), ("holdsTabs", state.hasTabs),
                ]
                self.init(
                    item: folder.rawValue, kind: "folder", depth: row.depth, title: state.displayTitle, panes: nil,
                    flags: flags.filter(\.1).map(\.0))
            default: return nil
            }
        }

        var shape: [String] { [item.uuidString, kind, "\(depth)"] + (panes ?? []).map(\.uuidString) }
    }
#endif
