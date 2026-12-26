import OdyDomain

#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct DragSpot: Decodable {
        var row: UUID?
        var band: String?
        var side: String?
        var indent: Int?
        var tile: Int?
        var page: [Double]?
        var dock: UUID?
        var header: Bool?

        @MainActor
        func point(in drag: SidebarDrag, lead: ItemID, state: SidebarState) -> CGPoint? {
            if let row, let rect = drag.rows[LegacySidebarQueries.item(row, in: state)]?.rect {
                let x = side.map { $0 == "right" ? rect.midX + 30 : rect.midX - 30 }
                switch band {
                case "above": return CGPoint(x: x ?? rect.minX + 12 + CGFloat(indent ?? 0) * 16, y: rect.minY + 2)
                case "below": return CGPoint(x: x ?? rect.minX + 12 + CGFloat(indent ?? 0) * 16, y: rect.maxY - 2)
                default: return CGPoint(x: x ?? rect.midX, y: rect.minY + 20)
                }
            }
            if let tile, let space = drag.sidebar.shownSpace {
                let tiles = drag.sidebar.favorites(of: space)?.tiles ?? []
                let others = tiles.filter { ItemID.tab($0.tab) != lead }.count
                let slots = FavoritesGrid.Layout(count: others + 1, width: drag.grid.width)
                let origin = slots.origin(of: tile)
                return CGPoint(
                    x: drag.grid.minX + 8 + origin.x + slots.tileWidth / 2, y: drag.grid.minY + 8 + origin.y + 20)
            }
            if let page, page.count == 2 {
                let area = drag.pageArea
                return CGPoint(x: area.minX + area.width * page[0], y: area.minY + area.height * page[1])
            }
            if let dock, let rect = drag.dockItems[SpaceID(dock)] { return CGPoint(x: rect.midX, y: rect.midY) }
            if header == true, let space = drag.sidebar.shownSpace, let rect = drag.lists[space]?.header {
                return CGPoint(x: rect.midX, y: rect.midY)
            }
            return row == nil && tile == nil && page == nil && dock == nil ? CGPoint(x: -400, y: -400) : nil
        }
    }

    struct DropSpot: Decodable {
        var space: UUID?
        var favorites: Int?
        var pinned: Int?
        var ordinary: Int?
        var folder: UUID?
        var index: Int?
        var into: UUID?
        var join: UUID?
        var last: Bool?
        var pane: Int?
        var replace: Int?
        var vertical: Bool?

        @MainActor
        func placement(shown: SpaceID, state: SidebarState) -> DropPlacement? {
            let space = space.map { SpaceID($0) } ?? shown
            let orientation: TabLayout.Orientation = vertical == true ? .vertical : .horizontal
            if let favorites { return .favorites(space, index: favorites) }
            if let pinned { return .list(.pinned(space), index: pinned) }
            if let ordinary { return .list(.ordinary(space), index: ordinary) }
            if let folder { return .list(.folder(FolderID(folder)), index: index ?? 0) }
            if let into { return .into(FolderID(into)) }
            if let join { return .join(LegacySidebarQueries.item(join, in: state), last: last ?? false) }
            if let pane { return .panes(PaneProposal(target: .insert(pane), orientation: orientation)) }
            if let replace { return .panes(PaneProposal(target: .replace(replace), orientation: orientation)) }
            return nil
        }
    }
#endif
