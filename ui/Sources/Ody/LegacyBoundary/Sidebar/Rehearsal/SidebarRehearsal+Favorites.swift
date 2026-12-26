import OdyDomain

#if DEBUG
    import AppKit
    import OdyApplication
    import OdyDomain

    extension SidebarRehearsal {
        func favorites(_ label: String, probes: [Double]) -> FavoritesReport {
            let privacy = RuntimePrivacy(legacy)
            var checks: [String] = []
            let windows = legacy.windows.map { window in
                let hidden = privacy.hides(window: window.id)
                let layout = window.window?.contentViewController as? WindowLayoutController
                let spaces = window.spaces.map { SpaceID($0.id) }
                let tray = layout.map {
                    SidebarTray(
                        extensions: window.features.extensions, sidebar: window.sidebar, chrome: window.rowChrome,
                        layout: $0, showsToolbar: false)
                }
                let holds: (FavoritesList) -> Bool = { tray?.extensions(beside: $0).isEmpty == false }
                let shown = window.sidebar.shownSpace
                let kept = stored(for: window)
                let live = pager(
                    spaces, shown: shown, probes: probes, from: window.sidebar.queries, holds: holds,
                    window: window, into: &checks)
                let other = pager(
                    spaces, shown: shown, probes: probes, from: kept, holds: holds, window: window, into: &checks)
                if hidden, !live.lists.isEmpty { checks.append("a private window lists Favorites") }
                return FavoritesReport.Window(
                    window: window.id, isPrivate: hidden, shownSpace: hidden ? nil : shown,
                    position: layout.map { Double($0.sidebarPage) }, isPaging: layout?.isPaging,
                    legacy: hidden ? nil : live, stored: hidden ? nil : other, pages: spaces.count,
                    lists: live.lists.count)
            }
            return FavoritesReport(label: label, probes: probes, windows: windows, checks: checks)
        }

        private func pager(
            _ spaces: [SpaceID], shown: SpaceID?, probes: [Double], from queries: any SidebarQueries,
            holds: (FavoritesList) -> Bool, window: WindowModel, into checks: inout [String]
        ) -> FavoritesReport.Pager {
            let scope = WindowSidebar(window: window.windowID, queries: queries, commands: NoSidebarCommands.shared)
            let pager = scope.pager(spaces, holdsExtensions: holds)
            let favoriteRuns = pager.favoriteRuns
            let covered = favoriteRuns.flatMap { Array($0.pages) }
            if Set(covered).count != covered.count {
                checks.append("window \(window.id) pages one Space in two Favorites runs")
            }
            let lists = spaces.compactMap { space -> FavoritesReport.List? in
                guard let list = queries.favorites(of: space) else { return nil }
                if Set(list.order).count != list.order.count {
                    checks.append("window \(window.id) lists a Favorite twice in space \(space)")
                }
                let tiles = list.tiles.map { tile -> FavoritesReport.Tile in
                    if tile.isSplit, let state = queries.split(tile.tab, in: space) {
                        return .init(
                            tab: tile.tab.rawValue, contents: tile.contents.map(\.rawValue), title: state.name,
                            flags: state.isSelected ? ["selected"] : [])
                    }
                    guard let content = tile.contents.first, let state = queries.tab(content, in: space) else {
                        checks.append("window \(window.id) lists a Favorite with no state in space \(space)")
                        return .init(
                            tab: tile.tab.rawValue, contents: tile.contents.map(\.rawValue), title: nil, flags: [])
                    }
                    return .init(
                        tab: tile.tab.rawValue, contents: [content.rawValue], title: state.title,
                        flags: state.isCurrent ? ["current"] : [])
                }
                return .init(
                    space: space, membership: "\(list.membership)", profile: list.profile,
                    invitesFirst: list.invitesFirst, tiles: tiles)
            }
            return FavoritesReport.Pager(
                pages: pager.pages.map { $0?.space },
                favoriteRuns: favoriteRuns.map { .init($0, shown: shown, probes: probes) },
                extensionRuns: pager.extensionRuns.map { .init($0, shown: shown, probes: probes) }, lists: lists)
        }
    }

    @MainActor
    final class NoSidebarCommands: SidebarCommands {
        static let shared = NoSidebarCommands()
        func perform(_ command: SidebarCommand) {}
        func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool { false }
        func open(_ link: URL, at placement: DropPlacement) -> Bool { false }
    }
#endif
