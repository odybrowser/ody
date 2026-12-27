import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

extension SidebarDrag {
    func settle(front: ItemID, on target: Target?, layout: WindowLayoutController) {
        let before = rows[front]?.rect
        let waits = target.map { !$0.placement.isFavorites && $0.placement.entered == nil } == true
        Task {
            for _ in 0..<(waits ? 8 : 1) {
                try? await Task.sleep(for: .milliseconds(15))
                if let rect = rows[front]?.rect, rect != before { break }
            }
            let landing: CGRect =
                switch target?.placement {
                case .into(let folder):
                    rows[front]?.rect.insetBy(dx: 0, dy: 2)
                        ?? rows[.folder(folder)]?.rect.insetBy(dx: 0, dy: 2) ?? origin
                case .favorites: gap
                case .list, .join, .panes: rows[front]?.rect.insetBy(dx: 0, dy: 2) ?? origin
                case nil: origin
                }
            let anchor = morph == 1 ? tileAnchor : rowAnchor
            withAnimation(.easeOut(duration: 0.16)) {
                location = CGPoint(x: landing.minX + anchor.x, y: landing.minY + anchor.y)
                pageCard = 0
            }
            try? await Task.sleep(for: .milliseconds(280))
            clear()
            layout.setHold(.drag, false)
        }
    }

    func clear() {
        grab = nil
        stack = []
        target = nil
        settling = false
        showsPrevious = false
        overOwnPage = false
        pageCard = 0
        contents = [:]
    }

    func begin(
        _ grab: SidebarGrab, glyph: SidebarCellButton.Glyph, start: CGPoint, layout: WindowLayoutController
    ) {
        let space = sidebar.shownSpace
        let favorites = space.flatMap { sidebar.favorites(of: $0)?.tiles } ?? []
        let others = favorites.filter { ItemID.tab($0.tab) != grab.lead }.count
        let slots = FavoritesGrid.Layout(count: others + 1, width: layout.sidebarWidth)
        rowSize = CGSize(width: layout.sidebarWidth - 16, height: 36)
        tileSize = CGSize(width: favorites.isEmpty ? 47 : slots.tileWidth, height: 47)
        if grab.origin == .favorites, let rect = grab.lead.tab.flatMap({ tiles[$0] }) {
            origin = rect
            tileAnchor = CGPoint(x: start.x - rect.minX, y: start.y - rect.minY)
            rowAnchor = CGPoint(x: 18 + tileAnchor.x - rect.width / 2, y: tileAnchor.y * 36 / 47)
            morph = 1
        } else {
            let card = rows[grab.lead]?.rect.insetBy(dx: 0, dy: 2) ?? CGRect(origin: start, size: rowSize)
            origin = card
            rowAnchor = CGPoint(x: start.x - card.minX, y: start.y - card.minY)
            tileAnchor = CGPoint(
                x: min(max(tileSize.width / 2 + rowAnchor.x - 18, 6), tileSize.width - 6), y: rowAnchor.y * 47 / 36)
            morph = 0
        }
        self.grab = grab
        originSpace = space
        var held: [ItemID: [ContentID]] = [:]
        for item in [grab.lead] + grab.members { held[item] = space.map { sidebar.contents(of: item, in: $0) } ?? [] }
        contents = held
        let shown = space.flatMap(sidebar.current).flatMap { current in
            grab.members.first { held[$0]?.contains(current) == true }
        }
        let front = shown ?? grab.lead
        stack = grab.members.filter { $0 == front } + grab.members.filter { $0 != front }
        self.glyph = glyph
        layout.setHold(.drag, true)
    }
}
