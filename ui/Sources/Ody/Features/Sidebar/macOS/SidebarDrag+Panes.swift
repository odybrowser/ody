import OdyApplication
import OdyDomain
import SwiftUI

extension SidebarDrag {
    private enum Edge {
        case left
        case right
        case top
        case bottom

        var isLeading: Bool { self == .left || self == .top }

        var orientation: TabLayout.Orientation { self == .left || self == .right ? .horizontal : .vertical }
    }

    func paneProposal(at point: CGPoint) -> PaneProposal? {
        overOwnPage = false
        guard let grab, grab.members.isEmpty, pageArea.contains(point), !sidebarArea.contains(point),
            pagingOffset(at: point) == nil, conditions().allowsPageDrop
        else {
            heldInsert = nil
            return nil
        }
        showPrevious()
        let shown = presentation.snapshot?.contents ?? []
        guard leadIsPlain, let lead = leadContents.first else { return nil }
        guard let space = sidebar.shownSpace, sidebar.current(in: space) != nil else {
            return PaneProposal(target: .replace(0), orientation: .horizontal)
        }
        let own = shown == [lead]
        guard
            sidebar.accepts(
                .items(grab), at: .panes(PaneProposal(target: .insert(0), orientation: .horizontal)))
        else { return nil }
        overOwnPage = own
        if let held = heldInsert {
            let count = shown.count + 1
            let vertical = held.orientation == .vertical
            let slots = PaneGeometry.frames(
                Array(repeating: 1 / Double(count), count: count), in: pageArea, vertical: vertical)
            let reach = PaneMetrics.handle
            if held.index < slots.count,
                slots[held.index].insetBy(dx: vertical ? 0 : -reach, dy: vertical ? -reach : 0).contains(point)
            {
                if shown.count == 1, let edge = slotEdge(at: point, in: slots[held.index], held: held) {
                    heldInsert = (edge.isLeading ? 0 : 1, edge.orientation)
                }
                return heldInsert.map { PaneProposal(target: .insert($0.index), orientation: $0.orientation) }
            }
        }
        let isSplit = shown.count > 1
        let orientation = isSplit ? presentation.orientation : .horizontal
        let frames = PaneGeometry.frames(
            presentation.snapshot?.shares ?? [1], in: pageArea, vertical: orientation == .vertical)
        guard let pane = frames.firstIndex(where: { $0.insetBy(dx: -5, dy: -5).contains(point) }) else {
            heldInsert = nil
            return nil
        }
        guard let edge = edge(at: point, in: frames[pane], isSplit: isSplit, orientation: orientation),
            shown.count < Tab.contentLimit
        else {
            heldInsert = nil
            return own ? nil : PaneProposal(target: .replace(pane), orientation: orientation)
        }
        let index = edge.isLeading ? pane : pane + 1
        let proposal = PaneProposal(target: .insert(index), orientation: isSplit ? orientation : edge.orientation)
        heldInsert = (index, proposal.orientation)
        return proposal
    }

    func pageCardSize() -> CGSize {
        let shown = presentation.snapshot?.contents.count ?? 0
        let count = shown + 1
        let frames = PaneGeometry.frames(
            Array(repeating: 1 / Double(count), count: count), in: pageArea,
            vertical: shown > 1 && presentation.orientation == .vertical)
        let scale = 249 / max(pageArea.height, 1)
        return CGSize(width: (frames.first?.width ?? 0) * scale, height: (frames.first?.height ?? 0) * scale)
    }

    private func edge(at point: CGPoint, in frame: CGRect, isSplit: Bool, orientation: TabLayout.Orientation)
        -> Edge?
    {
        let x = (point.x - frame.minX) / frame.width
        if !isSplit {
            if point.y <= frame.minY + min(frame.height / 4, 50) { return .top }
            if point.y >= frame.maxY - 40 { return .bottom }
            return x <= 0.4 ? .left : x >= 0.6 ? .right : nil
        }
        if orientation == .horizontal {
            let side = min(frame.width / 3, 80)
            return point.x <= frame.minX + side ? .left : point.x >= frame.maxX - side ? .right : nil
        }
        let end = min(frame.height / 3, 50)
        return point.y <= frame.minY + end ? .top : point.y >= frame.maxY - end ? .bottom : nil
    }

    private func slotEdge(
        at point: CGPoint, in slot: CGRect, held: (index: Int, orientation: TabLayout.Orientation)
    ) -> Edge? {
        let side = min(slot.width / 10, 100)
        let end = min(slot.height / 10, 100)
        if held.orientation == .horizontal {
            let fromOuterEdge = held.index == 0 ? point.x - slot.minX : slot.maxX - point.x
            if fromOuterEdge <= side + 100 { return nil }
            return point.y > slot.maxY - end ? .bottom : point.y < slot.minY + end ? .top : nil
        }
        let fromOuterEdge = held.index == 0 ? point.y - slot.minY : slot.maxY - point.y
        if fromOuterEdge <= end + 100 { return nil }
        return point.x < slot.minX + side ? .left : point.x > slot.maxX - side ? .right : nil
    }
}
