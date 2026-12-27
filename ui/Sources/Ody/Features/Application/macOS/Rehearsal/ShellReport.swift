#if DEBUG
    import AppKit
    import ODK
    import OdyApplication
    import OdyDomain

    struct ShellReport: Encodable {
        struct Window: Encodable {
            var id: String
            var kind: String
            var title: String
            var isKey: Bool
            var shownSpace: String
            var selected: String?
            var presented: [String]
            var pages: [String: String]
            var peeks: Int
            var favorites: [String]
            var pinned: [String]
            var ordinary: [String]
            var expandedFolders: [String]
            var collapsedPinned: [String]
            var recent: [String]
            var sidebarMode: String
            var commandBar: Bool
            var dialog: Bool
        }

        struct Store: Encodable {
            var context: String
            var spaces: [String]
            var windows: [String]
            var tabs: Int
            var contents: Int
            var folders: Int
            var archive: Int
            var transfers: Int
            var sessionLinks: Int
            var choices: [String: [String]]
        }

        struct Snapshot: Encodable {
            var label: String
            var windows: [Window]
            var stores: [Store]
            var directory: [String]
            var savedWindows: [String]
            var closedWindows: [String]
            var isFrozen: Bool
            var unresolvedTransfers: Int
        }

        var launch: StorageLaunch
        var outcomes: [ShellRehearsal.Outcome]
        var snapshots: [Snapshot]

        @MainActor
        static func snapshot(_ label: String, of delegate: ApplicationDelegate) -> Snapshot {
            let app = delegate.app
            let stores = app.stores
            return Snapshot(
                label: label, windows: app.windows.all.map(window),
                stores: stores.stores.values.sorted { "\($0.context)" < "\($1.context)" }.map(store),
                directory: stores.directory.references.map { reference in
                    "\(reference.context.profile.rawValue.uuidString.prefix(8)):"
                        + (stores.store(reference.context)?.space(reference.space)?.name ?? "?")
                },
                savedWindows: app.storage.application.records.windows.values.map { short($0.id.rawValue) }.sorted(),
                closedWindows: app.storage.application.records.closed.map { short($0.window.id.rawValue) },
                isFrozen: app.storage.coordinator.isFrozen, unresolvedTransfers: app.storage.transfers.unresolved.count)
        }

        static func short(_ id: UUID) -> String { String(id.uuidString.prefix(8)) }

        @MainActor
        private static func store(_ store: TabStore) -> Store {
            let records = store.records
            let contents = records.tabs.values.flatMap(\.contents)
            var choices: [String: [String]] = [:]
            for folder in records.folders.values {
                guard let chosen = folder.choices, !chosen.isEmpty else { continue }
                choices[folder.title] =
                    chosen.hiddenLinks.map(\.absoluteString).sorted() + (chosen.filters.map { $0.sorted() } ?? [])
            }
            return Store(
                context: "\(short(store.context.profile.rawValue)):\(store.context.mode)",
                spaces: records.spaces.values.map { "\($0.name)|\($0.isShared ? "shared" : "window")" }.sorted(),
                windows: records.windows.map { short($0.rawValue) }.sorted(), tabs: records.tabs.count,
                contents: contents.count, folders: records.folders.count, archive: records.archive.count,
                transfers: records.transfers.count, sessionLinks: contents.filter { $0.session != nil }.count,
                choices: choices)
        }

        @MainActor
        private static func window(_ scope: WindowScope) -> Window {
            let shown = scope.selection.shownSpace
            let queries = scope.sidebarQueries
            let outline = queries.outline(of: shown)
            func title(_ content: ContentID) -> String {
                queries.tab(content, in: shown)?.title ?? scope.records.content(content)?.title ?? "?"
            }
            func rows(_ rows: [SidebarOutline.Row]) -> [String] {
                rows.map { row in
                    let indent = String(repeating: "  ", count: row.depth)
                    switch row.kind {
                    case .tab(let content): return indent + title(content)
                    case .split(let contents): return indent + "[" + contents.map(title).joined(separator: " | ") + "]"
                    case .folder(let isExpanded, _):
                        let name = row.item.folder.flatMap { queries.folder($0, in: shown)?.title } ?? "?"
                        return indent + (isExpanded ? "▾ " : "▸ ") + name
                    }
                }
            }
            let recency = scope.state.local.recency
            return Window(
                id: short(scope.id.rawValue), kind: "\(scope.kind)", title: scope.window?.title ?? "",
                isKey: scope.window?.isKeyWindow == true, shownSpace: scope.records.space(shown)?.name ?? "?",
                selected: scope.selection.current.map(title), presented: scope.selection.presented.map(title),
                pages: Dictionary(
                    scope.pages.contents.map { (title($0.key), $0.value.url?.absoluteString ?? "") }
                ) { first, _ in first }, peeks: scope.pages.peeks.count,
                favorites: queries.favorites(of: shown)?.tiles.map { $0.contents.map(title).joined(separator: " | ") }
                    ?? [],
                pinned: rows(outline?.pinned ?? []), ordinary: rows(outline?.ordinary ?? []),
                expandedFolders: scope.state.local.expandedFolders.compactMap { scope.records.folder($0)?.title }
                    .sorted(),
                collapsedPinned: scope.state.local.collapsedPinned.compactMap { scope.records.space($0)?.name }
                    .sorted(),
                recent: recency.keys.sorted {
                    (recency[$0]?.latest ?? .distantPast) > (recency[$1]?.latest ?? .distantPast)
                }
                .map(title),
                sidebarMode: "\(scope.chrome.mode)", commandBar: scope.features.commandBar.bar != nil,
                dialog: scope.features.shownDialog != nil)
        }
    }
#endif
