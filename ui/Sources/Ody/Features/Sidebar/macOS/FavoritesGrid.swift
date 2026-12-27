import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct FavoritesGrid: View {
    struct Layout {
        let rows: Int
        let columns: Int
        let tileWidth: CGFloat

        init(count: Int, width: CGFloat) {
            let most = min(4, max(1, Int((width - 8) / 55)))
            rows = max(1, (count + most - 1) / most)
            columns = max(1, (count + rows - 1) / rows)
            tileWidth = (width - 16 - CGFloat(columns - 1) * 8) / CGFloat(columns)
        }

        var height: CGFloat { CGFloat(rows) * 47 + CGFloat(rows - 1) * 8 }

        func origin(of index: Int) -> CGPoint {
            CGPoint(x: CGFloat(index % columns) * (tileWidth + 8), y: CGFloat(index / columns) * 55)
        }
    }

    struct Slot: Identifiable {
        static let gapID = UUID()
        let id: UUID
        var tile: FavoritesList.Tile?
        var isLifted = false
    }

    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let space: SpaceID
    let list: FavoritesList
    let drag: SidebarDrag?

    private var showsHint: Bool {
        list.tiles.isEmpty && (list.invitesFirst || drag?.revealedFavorites == list.profile)
    }

    private var slots: [Slot] { Self.slots(list.tiles, drag: drag) }

    private var grid: Layout {
        Layout(count: slots.filter { !$0.isLifted }.count, width: layout.sidebarWidth)
    }

    static func slots(_ tiles: [FavoritesList.Tile], drag: SidebarDrag?) -> [Slot] {
        let all = tiles.map { Slot(id: $0.tab.rawValue, tile: $0) }
        guard let drag, let grab = drag.grab else { return all }
        let dragged = grab.lead.tab
        var slots = all.filter { $0.tile?.tab != dragged }
        if case .favorites(_, let index) = drag.target?.placement {
            slots.insert(Slot(id: Slot.gapID), at: min(index, slots.count))
        }
        if var lifted = all.first(where: { $0.tile?.tab == dragged }) {
            lifted.isLifted = true
            slots.append(lifted)
        }
        return slots
    }

    var height: CGFloat {
        if showsHint { return 105.5 }
        return list.tiles.isEmpty ? 0 : grid.height + 16
    }

    var body: some View {
        let slots = self.slots
        let grid = self.grid
        return ZStack(alignment: .topLeading) {
            if showsHint {
                FavoritesHint(
                    isTargeted: drag?.target?.placement.isFavorites == true,
                    dismiss: list.invitesFirst
                        ? { sidebar.perform(.dismissFavoritesInvitation(list.profile)) } : nil)
            }
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                let origin = grid.origin(of: slot.isLifted ? 0 : index)
                Group {
                    if let tile = slot.tile, tile.isSplit {
                        FavoriteSplitTile(
                            sidebar: sidebar, chrome: chrome, layout: layout, tab: tile.tab, space: space,
                            width: grid.tileWidth, isShown: drag != nil)
                    } else if let tile = slot.tile, let content = tile.contents.first {
                        FavoriteTile(
                            sidebar: sidebar, chrome: chrome, layout: layout, tab: tile.tab, content: content,
                            space: space,
                            width: grid.tileWidth, isShown: drag != nil)
                    } else {
                        Color.clear.sidebarDragFrame { drag?.gap = $0 }
                    }
                }
                .frame(width: grid.tileWidth, height: 47)
                .padding(.leading, origin.x)
                .padding(.top, origin.y)
                .opacity(slot.isLifted ? 0 : 1)
            }
        }
        .animation(.spring(response: 0.23, dampingFraction: 1), value: slots.filter { !$0.isLifted }.map(\.id))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding([.horizontal, .top], 8)
        .frame(height: height, alignment: .top)
    }
}
