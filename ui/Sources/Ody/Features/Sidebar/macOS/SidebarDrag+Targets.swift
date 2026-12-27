import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

extension SidebarDrag {
    private struct Slot {
        var list: DropPlacement.List
        var index: Int
        var depth: Int
    }

    func target(at point: CGPoint) -> Target? {
        guard grab != nil || isLinkDrag, let space = sidebar.shownSpace, let list = lists[space],
            let outline = sidebar.outline(of: space),
            isLinkDrag || sidebarArea.contains(point) || pagingOffset(at: point) == nil
        else { return nil }
        if !isLinkDrag, let dock = dockItems.first(where: { $0.value.contains(point) })?.key {
            let placement = DropPlacement.list(.ordinary(dock), index: 0)
            guard !movesFolder, sidebar.accepts(payload, at: placement) else { return nil }
            return Target(placement: placement, dock: dock)
        }
        if grid.contains(point) { return gridTarget(at: point, in: space) }
        guard list.area.contains(point) else { return nil }
        let boundary =
            list.divider?.midY ?? (list.newTab != .zero ? list.newTab.minY : nil)
            ?? outline.pinned.compactMap { rows[$0.item]?.rect.maxY }.max() ?? list.pinnedTop
        if point.y < boundary, outline.allowsPinning {
            return pinnedTarget(at: point, list: list, outline: outline)
        }
        guard !movesFolder else { return nil }
        let items = outline.ordinary.map(\.item)
        let index = items.filter { (rows[$0]?.rect.midY ?? .infinity) < point.y }.count
        let y: CGFloat =
            if index < items.count, let rect = rows[items[index]]?.rect {
                rect.minY
            } else if let last = items.last, let rect = rows[last]?.rect {
                rect.maxY + 1
            } else {
                list.newTab.maxY + 1
            }
        if let row = joinTarget(at: point, among: items) {
            return Target(placement: .join(row, last: point.x > rows[row]?.rect.midX ?? .infinity))
        }
        return Target(placement: .list(.ordinary(space), index: index), line: line(at: y, in: list))
    }

    private func gridTarget(at point: CGPoint, in space: SpaceID) -> Target? {
        guard let grab, !movesFolder else { return nil }
        let tiles = sidebar.favorites(of: space)?.tiles ?? []
        let others = tiles.filter { ItemID.tab($0.tab) != grab.lead }.count
        let slots = FavoritesGrid.Layout(count: others + 1, width: grid.width)
        let column = Int((point.x - grid.minX - 4) / (slots.tileWidth + 8))
        let row = Int((point.y - grid.minY - 4) / 55)
        let index = min(max(row, 0), slots.rows - 1) * slots.columns + min(max(column, 0), slots.columns - 1)
        return Target(placement: .favorites(space, index: min(index, others)))
    }

    private func line(at y: CGFloat, in list: ListFrame, depth: Int = 0) -> CGRect {
        let indent = CGFloat(depth) * 16
        return CGRect(
            x: list.area.minX + 16 + indent, y: y - 4, width: max(list.area.width - 27 - indent, 20), height: 8)
    }

    private func pinnedTarget(at point: CGPoint, list: ListFrame, outline: SidebarOutline) -> Target? {
        let root = DropPlacement.List.pinned(outline.space)
        if point.y >= list.header.minY, point.y < list.header.maxY {
            joinCandidate = nil
            let placement = DropPlacement.list(root, index: 0)
            return sidebar.accepts(payload, at: placement) ? Target(placement: placement, header: outline.space) : nil
        }
        guard outline.holdsPinned else { return nil }
        let pinned = outline.pinned
        for row in pinned {
            guard let folder = row.item.folder, let rect = rows[row.item]?.rect, rect.contains(point),
                point.y >= rect.minY + 9, point.y <= rect.maxY - 9
            else { continue }
            return sidebar.accepts(payload, at: .into(folder)) ? Target(placement: .into(folder)) : nil
        }
        if !movesFolder, let row = joinTarget(at: point, among: pinned.filter { !$0.isFolder }.map(\.item)) {
            return Target(placement: .join(row, last: point.x > rows[row]?.rect.midX ?? .infinity))
        }
        let slot = pinned.filter { (rows[$0.item]?.rect.midY ?? .infinity) < point.y }.count
        let y: CGFloat =
            if slot < pinned.count, let rect = rows[pinned[slot].item]?.rect {
                rect.minY
            } else if let last = pinned.last, let rect = rows[last.item]?.rect {
                rect.maxY + 1
            } else {
                list.pinnedTop
            }
        let above = slot > 0 ? pinned[slot - 1] : nil
        let below = slot < pinned.count ? pinned[slot] : nil
        if let below, let closed = outline.outermostClosed(over: below), let above,
            above.item == closed.item || outline.outermostClosed(over: above)?.item == closed.item
        {
            return nil
        }
        if outline.isPinnedCollapsed {
            return Target(
                placement: .list(root, index: above.map { $0.rootIndex + 1 } ?? 0), line: line(at: y, in: list))
        }
        let slots = slots(between: above, and: below, in: outline).filter {
            sidebar.accepts(payload, at: .list($0.list, index: $0.index))
        }
        let desired = max(0, Int(floor((point.x - (list.area.minX + 16)) / 16)))
        guard let chosen = slots.min(by: { abs($0.depth - desired) < abs($1.depth - desired) }) else { return nil }
        return Target(
            placement: .list(chosen.list, index: chosen.index), line: line(at: y, in: list, depth: chosen.depth))
    }

    private func slots(between above: SidebarOutline.Row?, and below: SidebarOutline.Row?, in outline: SidebarOutline)
        -> [Slot]
    {
        let root = DropPlacement.List.pinned(outline.space)
        guard let above else { return [Slot(list: root, index: 0, depth: 0)] }
        let floor = below?.depth ?? 0
        var found: [Slot] = []
        func chain(from row: SidebarOutline.Row) {
            var current = row
            while current.depth >= floor {
                found.append(Slot(list: current.parent, index: current.index + 1, depth: current.depth))
                guard current.depth > floor, current.parent != root,
                    let parent = outline.ancestors(of: current).first
                else { break }
                current = parent
            }
        }
        if let folder = above.item.folder, above.isExpanded {
            found.append(Slot(list: .folder(folder), index: 0, depth: above.depth + 1))
            if below?.parent != .folder(folder) { chain(from: above) }
        } else {
            chain(from: outline.outermostClosed(over: above) ?? above)
        }
        return found
    }

    private func joinTarget(at point: CGPoint, among items: [ItemID]) -> ItemID? {
        let band = { (rect: CGRect) in rect.minY + 11 <= point.y && point.y <= rect.minY + 32 }
        guard leadIsPlain || isLinkDrag,
            let row = items.first(where: { rows[$0].map { $0.rect.contains(point) && band($0.rect) } == true }),
            sidebar.accepts(payload, at: .join(row, last: false))
        else {
            joinCandidate = nil
            return nil
        }
        guard let candidate = joinCandidate, candidate.row == row else {
            joinCandidate = (row, .now)
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                if joinCandidate?.row == row { retarget() }
            }
            return target?.placement.joined == row ? row : nil
        }
        return Date.now.timeIntervalSince(candidate.since) >= 0.19 ? row : nil
    }
}
