import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

@MainActor @Observable
final class SidebarDrag {
    nonisolated static let space = "SidebarDrag"

    struct Target: Equatable {
        var placement: DropPlacement
        var line: CGRect?
        var header: SpaceID?
        var dock: SpaceID?
    }

    struct RowFrame {
        var rect: CGRect
        var space: SpaceID
    }

    struct ListFrame {
        var area = CGRect.zero
        var header = CGRect.zero
        var pinnedTop: CGFloat { header.maxY + 0.5 }
        var divider: CGRect?
        var newTab = CGRect.zero
    }

    struct Conditions {
        var allowsPageDrop: Bool
        var allowsPaging: Bool
    }

    struct HapticSource: Hashable {
        var space: SpaceID
        var placement: String
    }

    @ObservationIgnored var rows: [ItemID: RowFrame] = [:]
    @ObservationIgnored var lists: [SpaceID: ListFrame] = [:]
    @ObservationIgnored var grid = CGRect.zero
    @ObservationIgnored var gap = CGRect.zero
    @ObservationIgnored var tiles: [TabID: CGRect] = [:]
    @ObservationIgnored var pageArea = CGRect.zero
    @ObservationIgnored var sidebarArea = CGRect.zero
    @ObservationIgnored var dockItems: [SpaceID: CGRect] = [:]

    @ObservationIgnored let sidebar: WindowSidebar
    @ObservationIgnored let presentation: WindowPresentation
    @ObservationIgnored let conditions: () -> Conditions

    var grab: SidebarGrab?
    var stack: [ItemID] = []
    var isLinkDrag = false
    var revealedFavorites: ProfileID?
    var target: Target?
    var location = CGPoint.zero
    var morph: CGFloat = 0
    var pageCard: CGFloat = 0
    var cardSize = CGSize.zero
    var glyph = SidebarCellButton.Glyph.close
    var settling = false
    var rowSize = CGSize.zero
    var tileSize = CGSize.zero
    var rowAnchor = CGPoint.zero
    var tileAnchor = CGPoint.zero
    @ObservationIgnored var origin = CGRect.zero
    @ObservationIgnored var previous: ContentID?
    @ObservationIgnored var originSpace: SpaceID?
    @ObservationIgnored var contents: [ItemID: [ContentID]] = [:]
    @ObservationIgnored var edgePaging: (offset: Int, last: CGPoint, timer: Task<Void, Never>)?
    @ObservationIgnored var dockHover: (space: SpaceID, last: CGPoint, timer: Task<Void, Never>)?
    @ObservationIgnored var showsPrevious = false
    @ObservationIgnored var overOwnPage = false
    @ObservationIgnored var heldInsert: (index: Int, orientation: TabLayout.Orientation)?
    @ObservationIgnored private var hapticSlots: [HapticSource: Int] = [:]
    @ObservationIgnored var joinCandidate: (row: ItemID, since: Date)?

    init(sidebar: WindowSidebar, presentation: WindowPresentation, conditions: @escaping () -> Conditions) {
        self.sidebar = sidebar
        self.presentation = presentation
        self.conditions = conditions
    }

    var lineRect: CGRect? { settling ? nil : target?.line }

    var isActive: Bool { grab != nil && !settling }

    var payload: DropPayload { grab.map(DropPayload.items) ?? .link }

    var movesFolder: Bool { grab?.items.contains { $0.folder != nil } ?? false }

    var leadContents: [ContentID] { grab.flatMap { contents[$0.lead] } ?? [] }

    var leadIsPlain: Bool { grab?.lead.tab != nil && leadContents.count == 1 }

    func update(
        _ grab: SidebarGrab, glyph: SidebarCellButton.Glyph = .close, at location: CGPoint, start: CGPoint,
        previous: ContentID? = nil, layout: WindowLayoutController
    ) {
        guard !settling else { return }
        if self.grab?.lead != grab.lead {
            guard hypot(location.x - start.x, location.y - start.y) >= 4 else { return }
            begin(grab, glyph: glyph, start: start, layout: layout)
            self.previous = previous
        }
        self.location = location
        trackPagingEdge()
        if grid.width > 0, grid.height == 0, let space = sidebar.shownSpace,
            let list = sidebar.favorites(of: space),
            CGRect(
                x: grid.minX, y: grid.minY - SidebarAddressField.height, width: grid.width,
                height: SidebarAddressField.height + 1
            ).contains(location),
            !movesFolder
        {
            revealedFavorites = list.profile
        }
        retarget()
    }

    func updateLink(at point: CGPoint) {
        isLinkDrag = true
        location = point
        retarget()
    }

    @discardableResult
    func endLink() -> Target? {
        defer {
            isLinkDrag = false
            joinCandidate = nil
            target = nil
        }
        return isLinkDrag ? target : nil
    }

    func retarget() {
        let next = target(at: location)
        if next != target { target = next }
        trackDockHover()
        if let next, let space = sidebar.shownSpace, next.line != nil || next.placement.isFavorites {
            tick(at: next, in: space)
        }
        let proposal = next == nil ? paneProposal(at: location) : nil
        if proposal != presentation.proposal { presentation.proposal = proposal }
        let card: CGFloat = proposal != nil || next == nil && overOwnPage ? 1 : 0
        if card == 1 { cardSize = pageCardSize() }
        if card != pageCard { withAnimation(.easeOut(duration: 0.27)) { pageCard = card } }
        let shape: CGFloat = next?.placement.isFavorites == true ? 1 : 0
        if next != nil, shape != morph {
            withAnimation(.easeInOut(duration: shape == 1 ? 0.28 : 0.2)) { morph = shape }
        }
    }

    private func tick(at target: Target, in space: SpaceID) {
        let (source, slot): (String, Int) =
            switch target.placement {
            case .favorites(_, let index): ("favorites", index)
            case .list(let list, let index): ("\(list)", index)
            case .into, .join, .panes: ("", 0)
            }
        guard hapticSlots.updateValue(slot, forKey: HapticSource(space: space, placement: source)) != slot,
            !TabReorderingHaptics.isDisabled
        else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    func finish(layout: WindowLayoutController) {
        guard let grab, !settling else { return }
        revealedFavorites = nil
        heldInsert = nil
        edgePaging?.timer.cancel()
        edgePaging = nil
        dockHover?.timer.cancel()
        dockHover = nil
        joinCandidate = nil
        sidebar.perform(.clearSelection)
        if presentation.proposal != nil || target?.placement.joined != nil, !leadContents.isEmpty {
            if let target, target.placement.joined != nil {
                _ = sidebar.drop(grab, at: target.placement)
            } else if let proposal = presentation.proposal {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { _ = sidebar.drop(grab, at: .panes(proposal)) }
                presentation.proposal = nil
            }
            clear()
            return layout.setHold(.drag, false)
        }
        if let dock = target?.dock, dock != sidebar.shownSpace {
            showPrevious()
        } else if showsPrevious, sidebar.shownSpace == originSpace, let first = leadContents.first {
            if leadContents.count > 1, let tab = grab.lead.tab {
                sidebar.perform(.selectSplit(tab))
            } else {
                sidebar.perform(.select(first))
            }
        }
        showsPrevious = false
        overOwnPage = false
        settling = true
        let landed = target.flatMap { sidebar.drop(grab, at: $0.placement) ? $0 : nil }
        settle(front: stack.first ?? grab.lead, on: landed, layout: layout)
    }
}
