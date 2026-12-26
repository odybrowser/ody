import OdyApplication
import SwiftUI

@MainActor @Observable
final class SidebarDrag {
    nonisolated static let space = "SidebarDrag"

    enum Section: Equatable {
        case favorites
        case pinned
        case today
    }

    struct Target: Equatable {
        var section: Section
        var parentID: UUID?
        var index: Int
        var line: CGRect?
        var spaceHeaderID: UUID?
        var dropFolderID: UUID?
        var combine: UUID?
        var combinesLast = false
        var dockSpaceID: UUID?
    }

    struct RowFrame {
        var rect: CGRect
        var spaceID: UUID
    }

    struct ListFrame {
        var area = CGRect.zero
        var header = CGRect.zero
        var pinnedTop: CGFloat { header.maxY + 0.5 }
        var divider: CGRect?
        var newTab = CGRect.zero
    }

    @ObservationIgnored var rows: [UUID: RowFrame] = [:]
    @ObservationIgnored var lists: [UUID: ListFrame] = [:]
    @ObservationIgnored var grid = CGRect.zero
    @ObservationIgnored var gap = CGRect.zero
    @ObservationIgnored var tiles: [UUID: CGRect] = [:]
    @ObservationIgnored var pageArea = CGRect.zero
    @ObservationIgnored var sidebarArea = CGRect.zero
    @ObservationIgnored var dockItems: [UUID: CGRect] = [:]

    private(set) var entry: SidebarEntry?
    private(set) var memberIDs: [UUID] = []
    private(set) var stack: [SidebarEntry] = []
    private(set) var isLinkDrag = false
    private(set) var revealedFavoritesProfile: UUID?
    private(set) var source: Section?
    private(set) var target: Target?
    private(set) var location = CGPoint.zero
    private(set) var morph: CGFloat = 0
    private(set) var pageCard: CGFloat = 0
    private(set) var cardSize = CGSize.zero
    private(set) var glyph = SidebarCellButton.Glyph.close
    private(set) var settling = false
    private(set) var rowSize = CGSize.zero
    private(set) var tileSize = CGSize.zero
    private(set) var rowAnchor = CGPoint.zero
    private(set) var tileAnchor = CGPoint.zero
    @ObservationIgnored private var origin = CGRect.zero
    @ObservationIgnored private var previousTabID: UUID?
    @ObservationIgnored private var originSpaceID: UUID?
    @ObservationIgnored private var edgePaging: (offset: Int, last: CGPoint, timer: Task<Void, Never>)?
    @ObservationIgnored private var dockHover: (spaceID: UUID, last: CGPoint, timer: Task<Void, Never>)?
    @ObservationIgnored private var showsPrevious = false
    @ObservationIgnored private var overOwnPage = false
    @ObservationIgnored private var heldInsert: (index: Int, layoutOrientation: SidebarSplitViewData.LayoutOrientation)?
    @ObservationIgnored private var hapticSlots: [HapticSource: Int] = [:]
    @ObservationIgnored private var combineCandidate: (id: UUID, since: Date)?

    private struct HapticSource: Hashable {
        var spaceID: UUID
        var grid: Bool
        var parentID: UUID?
    }

    private enum Edge {
        case left
        case right
        case top
        case bottom
    }

    var lineRect: CGRect? { settling ? nil : target?.line }

    func update(
        _ entry: SidebarEntry, from section: Section, glyph: SidebarCellButton.Glyph, at location: CGPoint,
        start: CGPoint, previous: UUID? = nil, members: [UUID] = [], model: WindowModel,
        layout: WindowLayoutController
    ) {
        guard !settling else { return }
        if self.entry?.id != entry.id {
            guard hypot(location.x - start.x, location.y - start.y) >= 4 else { return }
            begin(entry, from: section, glyph: glyph, start: start, members: members, model: model, layout: layout)
            previousTabID = previous
        }
        self.location = location
        trackPagingEdge(model: model)
        if grid.width > 0, grid.height == 0, model.sidebarContext == .global,
            CGRect(
                x: grid.minX, y: grid.minY - SidebarAddressField.height, width: grid.width,
                height: SidebarAddressField.height + 1
            ).contains(location),
            !dragsFolder(model: model)
        {
            revealedFavoritesProfile = model.space?.profileID
        }
        retarget(model: model)
    }

    func updateLink(at point: CGPoint, model: WindowModel) {
        isLinkDrag = true
        location = point
        retarget(model: model)
    }

    @discardableResult
    func endLink() -> Target? {
        defer {
            isLinkDrag = false
            combineCandidate = nil
            target = nil
        }
        return isLinkDrag ? target : nil
    }

    private func retarget(model: WindowModel) {
        let next = target(at: location, model: model)
        if next != target { target = next }
        trackDockHover(model: model)
        if let next, next.line != nil || next.section == .favorites { tick(at: next, in: model.selectedSpaceID) }
        let dropTarget = next == nil ? splitViewDropTarget(at: location, model: model) : nil
        if dropTarget != model.proposedSplitViewDropTarget { model.proposedSplitViewDropTarget = dropTarget }
        let card: CGFloat = dropTarget != nil || next == nil && overOwnPage ? 1 : 0
        if card == 1 { cardSize = pageCardSize(model: model) }
        if card != pageCard { withAnimation(.easeOut(duration: 0.27)) { pageCard = card } }
        let shape: CGFloat = next?.section == .favorites ? 1 : 0
        if next != nil, shape != morph {
            withAnimation(.easeInOut(duration: shape == 1 ? 0.28 : 0.2)) { morph = shape }
        }
    }

    private func tick(at target: Target, in spaceID: UUID) {
        let source = HapticSource(spaceID: spaceID, grid: target.section == .favorites, parentID: target.parentID)
        guard hapticSlots.updateValue(target.index, forKey: source) != target.index,
            !TabReorderingHaptics.isDisabled
        else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }

    func finish(model: WindowModel, layout: WindowLayoutController) {
        guard let entry, !settling else { return }
        revealedFavoritesProfile = nil
        heldInsert = nil
        edgePaging?.timer.cancel()
        edgePaging = nil
        dockHover?.timer.cancel()
        dockHover = nil
        combineCandidate = nil
        model.clearMultiSelection()
        let memberIDs = memberIDs
        self.memberIDs = []
        if model.proposedSplitViewDropTarget != nil || target?.combine != nil, let tab = entry.tabs.first {
            if let combine = target?.combine, !memberIDs.isEmpty {
                model.combineIntoSplitView(memberIDs, onto: combine, last: target?.combinesLast == true)
            } else if let combine = target?.combine {
                model.combineIntoSplitView(tab.id, onto: combine, last: target?.combinesLast == true)
            } else {
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { model.acceptSplitViewDrop(of: tab.id) }
            }
            self.entry = nil
            stack = []
            target = nil
            source = nil
            showsPrevious = false
            overOwnPage = false
            pageCard = 0
            return layout.setHold(.drag, false)
        }
        if let spaceID = target?.dockSpaceID, spaceID != model.selectedSpaceID {
            showPrevious(model: model)
        } else if showsPrevious, model.selectedSpaceID == originSpaceID, let tab = entry.tabs.first {
            if case .splitView(let id, _) = entry { model.selectSplitView(id) } else { model.select(tab.id) }
        }
        showsPrevious = false
        overOwnPage = false
        settling = true
        let target = target
        if let target {
            if let dropFolderID = target.dropFolderID {
                if !memberIDs.isEmpty {
                    let moving = Set(memberIDs)
                    let anchor = model.state.tree[dropFolderID]?.childIDs.last { !moving.contains($0) }
                    model.moveItems(memberIDs, into: dropFolderID, after: anchor)
                } else {
                    model.moveItem(entry.id, into: dropFolderID, at: nil)
                }
            } else {
                switch target.section {
                case .favorites where !memberIDs.isEmpty:
                    model.favorite(memberIDs, at: target.index)
                case .favorites:
                    if let tab = entry.tabs.first {
                        let favorites = model.state.favoriteEntries(for: model.selectedSpaceID)
                        let from = source == .favorites ? favorites.firstIndex { $0.id == entry.id } : nil
                        model.favorite(
                            [tab.id],
                            at: from.map { $0 < target.index ? target.index + 1 : target.index } ?? target.index
                        )
                    }
                case .pinned, .today:
                    if let parentID = target.parentID {
                        if !memberIDs.isEmpty {
                            let top = model.state.topLevelItemIDs(in: memberIDs)
                            let siblings = model.state.tree[parentID]?.childIDs ?? []
                            let anchorID = siblings.prefix(target.index).last { !top.contains($0) }
                            model.moveItems(top, into: parentID, after: anchorID)
                        } else {
                            model.moveItem(entry.id, into: parentID, at: target.index)
                        }
                    }
                }
            }
        }
        let frontID = stack.first?.id ?? entry.id
        let before = rows[frontID]?.rect
        Task {
            for _ in 0..<(target.map { $0.section != .favorites && $0.dropFolderID == nil } == true ? 8 : 1) {
                try? await Task.sleep(for: .milliseconds(15))
                if let rect = rows[frontID]?.rect, rect != before { break }
            }
            let landing: CGRect =
                if let dropFolderID = target?.dropFolderID {
                    rows[frontID]?.rect.insetBy(dx: 0, dy: 2)
                        ?? rows[dropFolderID]?.rect.insetBy(dx: 0, dy: 2) ?? origin
                } else {
                    switch target?.section {
                    case .favorites: gap
                    case .pinned, .today: rows[frontID]?.rect.insetBy(dx: 0, dy: 2) ?? origin
                    case nil: origin
                    }
                }
            let anchor = morph == 1 ? tileAnchor : rowAnchor
            withAnimation(.easeOut(duration: 0.16)) {
                location = CGPoint(x: landing.minX + anchor.x, y: landing.minY + anchor.y)
                pageCard = 0
            }
            try? await Task.sleep(for: .milliseconds(280))
            self.entry = nil
            stack = []
            source = nil
            self.target = nil
            settling = false
            pageCard = 0
            layout.setHold(.drag, false)
        }
    }

    private func begin(
        _ entry: SidebarEntry, from section: Section, glyph: SidebarCellButton.Glyph, start: CGPoint,
        members: [UUID], model: WindowModel, layout: WindowLayoutController
    ) {
        let favorites = model.state.favoriteEntries(for: model.selectedSpaceID)
        let others = favorites.filter { $0.id != entry.id }.count
        let slots = FavoritesGrid.Layout(count: others + 1, width: layout.sidebarWidth)
        rowSize = CGSize(width: layout.sidebarWidth - 16, height: 36)
        tileSize = CGSize(width: favorites.isEmpty ? 47 : slots.tileWidth, height: 47)
        if section == .favorites, let rect = tiles[entry.id] {
            origin = rect
            tileAnchor = CGPoint(x: start.x - rect.minX, y: start.y - rect.minY)
            rowAnchor = CGPoint(x: 18 + tileAnchor.x - rect.width / 2, y: tileAnchor.y * 36 / 47)
            morph = 1
        } else {
            let card = rows[entry.id]?.rect.insetBy(dx: 0, dy: 2) ?? CGRect(origin: start, size: rowSize)
            origin = card
            rowAnchor = CGPoint(x: start.x - card.minX, y: start.y - card.minY)
            tileAnchor = CGPoint(
                x: min(max(tileSize.width / 2 + rowAnchor.x - 18, 6), tileSize.width - 6), y: rowAnchor.y * 47 / 36)
            morph = 0
        }
        self.entry = entry
        originSpaceID = model.selectedSpaceID
        memberIDs = members
        let frontID = model.selectedTabID.flatMap { members.contains($0) ? $0 : nil } ?? entry.id
        let entries: [SidebarEntry] = members.compactMap { id in
            if let tab = model.state.tree.tab(id) { return .tab(tab) }
            if let folder = model.state.tree.folder(id) { return .folder(folder) }
            return nil
        }
        stack = entries.filter { $0.id == frontID } + entries.filter { $0.id != frontID }
        source = section
        self.glyph = glyph
        layout.setHold(.drag, true)
    }

    private func splitViewDropTarget(at point: CGPoint, model: WindowModel) -> SplitViewDropTarget? {
        overOwnPage = false
        guard let entry, memberIDs.isEmpty, pageArea.contains(point), !sidebarArea.contains(point),
            pagingOffset(at: point) == nil, model.library == nil, !model.coversWindow
        else {
            heldInsert = nil
            return nil
        }
        showPrevious(model: model)
        let tabIDs = model.presentedTabIDs
        guard case .tab(let tab) = entry else { return nil }
        guard let anchorID = model.selectedTabID else {
            return SplitViewDropTarget(target: .replaceContent(0), layoutOrientation: .horizontal)
        }
        let own = tabIDs == [tab.id]
        guard
            own
                ? model.canAddSplitViewPane
                : !tabIDs.contains(tab.id)
                    && model.state.canMoveIntoSplitView(tab.id, of: anchorID, in: model.selectedSpaceID)
        else { return nil }
        overOwnPage = own
        if let held = heldInsert {
            let count = tabIDs.count + 1
            let vertical = held.layoutOrientation == .vertical
            let slots = PaneGeometry.frames(
                Array(repeating: 1 / Double(count), count: count), in: pageArea, vertical: vertical)
            let reach = PaneMetrics.handle
            if held.index < slots.count,
                slots[held.index].insetBy(dx: vertical ? 0 : -reach, dy: vertical ? -reach : 0).contains(point)
            {
                if tabIDs.count == 1, let edge = slotEdge(at: point, in: slots[held.index], held: held) {
                    heldInsert = (
                        edge == .left || edge == .top ? 0 : 1, edge == .left || edge == .right ? .horizontal : .vertical
                    )
                }
                return heldInsert.map {
                    SplitViewDropTarget(target: .insertContent($0.index), layoutOrientation: $0.layoutOrientation)
                }
            }
        }
        let splitID = model.state.splitViewID(containing: anchorID)
        let orientation =
            splitID == nil ? SidebarSplitViewData.LayoutOrientation.horizontal : model.splitViewLayoutOrientation
        let frames = PaneGeometry.frames(
            model.presentation.snapshot?.shares ?? [1], in: pageArea, vertical: orientation == .vertical)
        guard let pane = frames.firstIndex(where: { $0.insetBy(dx: -5, dy: -5).contains(point) }) else {
            heldInsert = nil
            return nil
        }
        let frame = frames[pane]
        let x = (point.x - frame.minX) / frame.width
        var edge: Edge?
        if splitID == nil {
            if point.y <= frame.minY + min(frame.height / 4, 50) {
                edge = .top
            } else if point.y >= frame.maxY - 40 {
                edge = .bottom
            } else if x <= 0.4 {
                edge = .left
            } else if x >= 0.6 {
                edge = .right
            }
        } else if orientation == .horizontal {
            let side = min(frame.width / 3, 80)
            edge = point.x <= frame.minX + side ? .left : point.x >= frame.maxX - side ? .right : nil
        } else {
            let end = min(frame.height / 3, 50)
            edge = point.y <= frame.minY + end ? .top : point.y >= frame.maxY - end ? .bottom : nil
        }
        guard let edge, tabIDs.count < SidebarSplitViewData.maxNumberSplit else {
            heldInsert = nil
            return own ? nil : SplitViewDropTarget(target: .replaceContent(pane), layoutOrientation: orientation)
        }
        let proposal = SplitViewDropTarget(
            target: .insertContent(edge == .left || edge == .top ? pane : pane + 1),
            layoutOrientation: splitID != nil ? orientation : edge == .left || edge == .right ? .horizontal : .vertical)
        if case .insertContent(let index) = proposal.target {
            heldInsert = (index, proposal.layoutOrientation)
        }
        return proposal
    }

    private func showPrevious(model: WindowModel) {
        guard !showsPrevious, model.selectedSpaceID == originSpaceID, let entry, let previousTabID,
            !entry.tabs.contains(where: { $0.id == previousTabID }),
            entry.tabs.contains(where: { $0.id == model.selectedTabID })
        else { return }
        model.select(previousTabID)
        showsPrevious = true
    }

    private func pagingOffset(at point: CGPoint) -> Int? {
        guard sidebarArea.width > 0, point.y >= sidebarArea.minY, point.y <= sidebarArea.maxY else { return nil }
        let x = point.x - sidebarArea.minX
        if x >= -80, x <= 20 { return -1 }
        if x >= sidebarArea.width - 20, x < sidebarArea.width + 30 { return 1 }
        return nil
    }

    private func trackPagingEdge(model: WindowModel) {
        let offset = pagingOffset(at: location)
        if let edge = edgePaging, edge.offset == offset,
            hypot(location.x - edge.last.x, location.y - edge.last.y) <= 3
        {
            edgePaging?.last = location
            return
        }
        edgePaging?.timer.cancel()
        edgePaging = nil
        guard let offset else { return }
        let timer = Task { [weak self] in
            var dwell = 0.45
            while true {
                try? await Task.sleep(for: .seconds(dwell))
                guard !Task.isCancelled, let self, entry != nil, !settling, NSEvent.pressedMouseButtons != 0 else {
                    return
                }
                page(by: offset, model: model)
                dwell = 1.06
            }
        }
        edgePaging = (offset, location, timer)
    }

    private func trackDockHover(model: WindowModel) {
        let spaceID = target?.dockSpaceID
        if let hover = dockHover, hover.spaceID == spaceID,
            hypot(location.x - hover.last.x, location.y - hover.last.y) <= 2
        {
            dockHover?.last = location
            return
        }
        dockHover?.timer.cancel()
        dockHover = nil
        guard let spaceID, spaceID != model.selectedSpaceID else { return }
        let timer = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, let self, entry != nil, !settling, NSEvent.pressedMouseButtons != 0 else {
                return
            }
            showPrevious(model: model)
            model.selectSpace(spaceID)
        }
        dockHover = (spaceID, location, timer)
    }

    private func page(by offset: Int, model: WindowModel) {
        guard model.sidebarContext == .global, model.library == nil, model.spaceCreation == nil else { return }
        showPrevious(model: model)
        model.selectAdjacentSpace(offset, canWrapAround: false)
        heldInsert = nil
        retarget(model: model)
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            if entry != nil, !settling { retarget(model: model) }
        }
    }

    private func slotEdge(
        at point: CGPoint, in slot: CGRect,
        held: (index: Int, layoutOrientation: SidebarSplitViewData.LayoutOrientation)
    ) -> Edge? {
        let side = min(slot.width / 10, 100)
        let end = min(slot.height / 10, 100)
        if held.layoutOrientation == .horizontal {
            let fromOuterEdge = held.index == 0 ? point.x - slot.minX : slot.maxX - point.x
            if fromOuterEdge <= side + 100 { return nil }
            return point.y > slot.maxY - end ? .bottom : point.y < slot.minY + end ? .top : nil
        }
        let fromOuterEdge = held.index == 0 ? point.y - slot.minY : slot.maxY - point.y
        if fromOuterEdge <= end + 100 { return nil }
        return point.x < slot.minX + side ? .left : point.x > slot.maxX - side ? .right : nil
    }

    private func pageCardSize(model: WindowModel) -> CGSize {
        let splitID = model.selectedTabID.flatMap(model.state.splitViewID(containing:))
        let count = model.presentedTabIDs.count + 1
        let frames = PaneGeometry.frames(
            Array(repeating: 1 / Double(count), count: count), in: pageArea,
            vertical: splitID != nil && model.splitViewLayoutOrientation == .vertical)
        let scale = 249 / max(pageArea.height, 1)
        return CGSize(width: (frames.first?.width ?? 0) * scale, height: (frames.first?.height ?? 0) * scale)
    }

    private func draggedItemIDs(model: WindowModel) -> [UUID] {
        if !memberIDs.isEmpty { return model.state.topLevelItemIDs(in: memberIDs) }
        return entry.map { [$0.id] } ?? []
    }

    private func dragsFolder(model: WindowModel) -> Bool {
        draggedItemIDs(model: model).contains { model.state.tree.folder($0) != nil }
    }

    private func canMoveDragged(into parentID: UUID, model: WindowModel) -> Bool {
        if isLinkDrag {
            return model.state.tree.folder(parentID)?.gitHub == nil
                && (model.state.tree[parentID]?.container != nil || model.state.containerDepth(of: parentID) != nil)
        }
        let ids = draggedItemIDs(model: model)
        guard !ids.isEmpty else { return false }
        return ids.allSatisfy { model.state.canMoveItem($0, into: parentID) }
    }

    private func target(at point: CGPoint, model: WindowModel) -> Target? {
        guard entry != nil || isLinkDrag, let list = lists[model.selectedSpaceID],
            isLinkDrag || sidebarArea.contains(point) || pagingOffset(at: point) == nil
        else { return nil }
        let draggingFolder = dragsFolder(model: model)
        if !isLinkDrag, let spaceID = dockItems.first(where: { $0.value.contains(point) })?.key {
            guard !draggingFolder, let unpinnedRootID = model.state.space(spaceID)?.unpinnedRootID,
                canMoveDragged(into: unpinnedRootID, model: model)
            else { return nil }
            return Target(section: .today, parentID: unpinnedRootID, index: 0, dockSpaceID: spaceID)
        }
        if grid.contains(point) {
            guard let entry, !draggingFolder else { return nil }
            let others = model.state.favoriteEntries(for: model.selectedSpaceID).filter { $0.id != entry.id }.count
            let slots = FavoritesGrid.Layout(count: others + 1, width: grid.width)
            let column = Int((point.x - grid.minX - 4) / (slots.tileWidth + 8))
            let row = Int((point.y - grid.minY - 4) / 55)
            let index = min(max(row, 0), slots.rows - 1) * slots.columns + min(max(column, 0), slots.columns - 1)
            return Target(section: .favorites, index: min(index, others))
        }
        guard list.area.contains(point) else { return nil }
        let pinnedRows = model.visiblePinnedRows(in: model.selectedSpaceID)
        let boundary =
            list.divider?.midY ?? (list.newTab != .zero ? list.newTab.minY : nil)
            ?? pinnedRows.compactMap { rows[$0.id]?.rect.maxY }.max() ?? list.pinnedTop
        let pinned = point.y < boundary && model.sidebarContext == .global
        if pinned {
            return pinnedTarget(at: point, list: list, pinnedRows: pinnedRows, model: model)
        }
        guard !draggingFolder, let unpinnedRootID = model.state.space(model.selectedSpaceID)?.unpinnedRootID else {
            return nil
        }
        let ids = model.state.entries(in: model.selectedSpaceID, pinned: false).map(\.id)
        let index = ids.filter { (rows[$0]?.rect.midY ?? .infinity) < point.y }.count
        let y: CGFloat =
            if index < ids.count, let rect = rows[ids[index]]?.rect {
                rect.minY
            } else if let last = ids.last, let rect = rows[last]?.rect {
                rect.maxY + 1
            } else {
                list.newTab.maxY + 1
            }
        if let combine = combineTarget(at: point, among: ids, model: model) {
            let last = point.x > rows[combine]?.rect.midX ?? .infinity
            return Target(section: .today, parentID: unpinnedRootID, index: index, combine: combine, combinesLast: last)
        }
        let line = CGRect(x: list.area.minX + 16, y: y - 4, width: list.area.width - 27, height: 8)
        return Target(section: .today, parentID: unpinnedRootID, index: index, line: line)
    }

    private func pinnedTarget(at point: CGPoint, list: ListFrame, pinnedRows: [SidebarRow], model: WindowModel)
        -> Target?
    {
        guard let pinnedRootID = model.state.space(model.selectedSpaceID)?.pinnedRootID else { return nil }
        if point.y >= list.header.minY, point.y < list.header.maxY {
            combineCandidate = nil
            guard canMoveDragged(into: pinnedRootID, model: model) else { return nil }
            return Target(section: .pinned, parentID: pinnedRootID, index: 0, spaceHeaderID: model.selectedSpaceID)
        }
        guard model.state.hasPinnedItems(in: model.selectedSpaceID) else { return nil }
        for row in pinnedRows where row.entry.folder != nil {
            guard let rect = rows[row.id]?.rect, rect.contains(point),
                point.y >= rect.minY + 9, point.y <= rect.maxY - 9
            else { continue }
            guard canMoveDragged(into: row.id, model: model) else { return nil }
            let count = model.state.tree[row.id]?.childIDs.count ?? 0
            return Target(section: .pinned, parentID: row.id, index: count, dropFolderID: row.id)
        }
        if !dragsFolder(model: model),
            let combine = combineTarget(
                at: point, among: pinnedRows.filter { $0.entry.folder == nil }.map(\.id), model: model)
        {
            let last = point.x > rows[combine]?.rect.midX ?? .infinity
            return Target(section: .pinned, parentID: pinnedRootID, index: 0, combine: combine, combinesLast: last)
        }
        let slot = pinnedRows.filter { (rows[$0.id]?.rect.midY ?? .infinity) < point.y }.count
        let y: CGFloat =
            if slot < pinnedRows.count, let rect = rows[pinnedRows[slot].id]?.rect {
                rect.minY
            } else if let last = pinnedRows.last, let rect = rows[last.id]?.rect {
                rect.maxY + 1
            } else {
                list.pinnedTop
            }
        let above = slot > 0 ? pinnedRows[slot - 1] : nil
        let below = slot < pinnedRows.count ? pinnedRows[slot] : nil
        let outermostCollapsed: (UUID) -> UUID? = { id in
            model.state.folderAncestors(of: id).reversed().first { !model.isFolderExpanded($0) }
        }
        if let below, let collapsed = outermostCollapsed(below.id),
            let above, above.id == collapsed || outermostCollapsed(above.id) == collapsed
        {
            return nil
        }
        if model.collapsedPinnedSpaces.contains(model.selectedSpaceID) {
            let index =
                above.flatMap { row -> Int? in
                    let top = model.state.folderAncestors(of: row.id).last ?? row.id
                    return model.state.tree.location(of: top).map { $0.index + 1 }
                } ?? 0
            let line = CGRect(x: list.area.minX + 16, y: y - 4, width: list.area.width - 27, height: 8)
            return Target(section: .pinned, parentID: pinnedRootID, index: index, line: line)
        }
        let minDepth = below?.depth ?? 0
        var candidates: [(parentID: UUID, index: Int, depth: Int)] = []
        func appendChain(startingFrom itemID: UUID, depth startDepth: Int) {
            var currentID = itemID
            var depth = startDepth
            while depth >= minDepth, let place = model.state.tree.location(of: currentID) {
                candidates.append((place.parentID, place.index + 1, depth))
                if depth == minDepth || place.parentID == pinnedRootID { break }
                currentID = place.parentID
                depth -= 1
            }
        }
        if let above {
            if above.entry.folder != nil, above.isExpanded {
                candidates.append((above.id, 0, above.depth + 1))
                if below?.parentID != above.id { appendChain(startingFrom: above.id, depth: above.depth) }
            } else if let collapsed = outermostCollapsed(above.id),
                let collapsedRow = pinnedRows.first(where: { $0.id == collapsed })
            {
                appendChain(startingFrom: collapsed, depth: collapsedRow.depth)
            } else {
                appendChain(startingFrom: above.id, depth: above.depth)
            }
        } else {
            candidates = [(pinnedRootID, 0, 0)]
        }
        candidates = candidates.filter { canMoveDragged(into: $0.parentID, model: model) }
        guard !candidates.isEmpty else { return nil }
        let desired = max(0, Int(floor((point.x - (list.area.minX + 16)) / 16)))
        let chosen = candidates.min { abs($0.depth - desired) < abs($1.depth - desired) }!
        let indent = CGFloat(chosen.depth) * 16
        let line = CGRect(
            x: list.area.minX + 16 + indent, y: y - 4, width: max(list.area.width - 27 - indent, 20), height: 8)
        return Target(section: .pinned, parentID: chosen.parentID, index: chosen.index, line: line)
    }

    private func combineTarget(at point: CGPoint, among ids: [UUID], model: WindowModel) -> UUID? {
        let held: UUID? = if case .tab(let tab) = entry { tab.id } else { nil }
        let band = { (rect: CGRect) in rect.minY + 11 <= point.y && point.y <= rect.minY + 32 }
        let canCombine = { (id: UUID) in
            if !self.memberIDs.isEmpty { return !model.combinedTabIDs(self.memberIDs, onto: id).isEmpty }
            return held.map { model.canCombineIntoSplitView($0, onto: id) } ?? model.canDropLink(inSplitView: id)
        }
        guard held != nil || isLinkDrag,
            let id = ids.first(where: { rows[$0].map { $0.rect.contains(point) && band($0.rect) } == true }),
            canCombine(id)
        else {
            combineCandidate = nil
            return nil
        }
        guard let candidate = combineCandidate, candidate.id == id else {
            combineCandidate = (id, .now)
            Task {
                try? await Task.sleep(for: .milliseconds(200))
                if combineCandidate?.id == id { retarget(model: model) }
            }
            return target?.combine == id ? id : nil
        }
        return Date.now.timeIntervalSince(candidate.since) >= 0.19 ? id : nil
    }
}

extension EnvironmentValues {
    @Entry var sidebarDrag: SidebarDrag?
}

struct SidebarLinkDrop: DropDelegate {
    let model: WindowModel
    let drag: SidebarDrag

    func validateDrop(info: DropInfo) -> Bool { info.hasItemsConforming(to: [.url]) }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        drag.updateLink(at: info.location, model: model)
        return DropProposal(operation: drag.target == nil ? .forbidden : .copy)
    }

    func dropExited(info: DropInfo) { drag.endLink() }

    func performDrop(info: DropInfo) -> Bool {
        guard let target = drag.endLink(), let provider = info.itemProviders(for: [.url]).first else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in
                if let splitID = target.combine {
                    model.openDroppedLink(url, inSplitView: splitID, last: target.combinesLast)
                } else if let dropFolderID = target.dropFolderID {
                    model.openDroppedLink(url, into: dropFolderID, at: nil)
                } else if let parentID = target.parentID {
                    model.openDroppedLink(url, into: parentID, at: target.index)
                }
            }
        }
        return true
    }
}

extension View {
    func sidebarDragFrame(_ report: @escaping (CGRect) -> Void) -> some View {
        onGeometryChange(for: CGRect.self) {
            $0.frame(in: .named(SidebarDrag.space))
        } action: {
            report($0)
        }
    }
}

struct SidebarDragLayer: View {
    let model: WindowModel
    let drag: SidebarDrag

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let line = drag.lineRect {
                SidebarDropLine()
                    .frame(width: line.width, height: line.height)
                    .offset(x: line.minX, y: line.minY)
            }
            if let entry = drag.entry {
                if drag.stack.isEmpty {
                    SidebarDragPreview(model: model, drag: drag, entry: entry, morph: drag.morph, card: drag.pageCard)
                } else {
                    let shown = Array(drag.stack.prefix(3).enumerated())
                    ForEach(shown.reversed(), id: \.element.id) { depth, item in
                        SidebarDragPreview(
                            model: model, drag: drag, entry: item, morph: drag.morph, depth: CGFloat(depth),
                            count: depth == 0 ? drag.stack.count : nil)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

private struct SidebarDropLine: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(theme.maxContrast).frame(height: 2).padding(.leading, 6)
            Circle().strokeBorder(theme.maxContrast, lineWidth: 2).frame(width: 8, height: 8)
        }
    }
}

private struct SidebarDragPreview: View, Animatable {
    let model: WindowModel
    let drag: SidebarDrag
    let entry: SidebarEntry
    var morph: CGFloat
    var card: CGFloat = 0
    var depth: CGFloat = 0
    var count: Int?
    @Environment(\.theme) private var theme

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(morph, card) }
        set {
            morph = newValue.first
            card = newValue.second
        }
    }

    var body: some View {
        let t = min(max(morph, 0), 1)
        let c = min(max(card, 0), 1)
        let baseWidth = drag.rowSize.width + (drag.tileSize.width - drag.rowSize.width) * t
        let baseHeight = drag.rowSize.height + (drag.tileSize.height - drag.rowSize.height) * t
        let baseAnchor = CGPoint(
            x: drag.rowAnchor.x + (drag.tileAnchor.x - drag.rowAnchor.x) * t,
            y: drag.rowAnchor.y + (drag.tileAnchor.y - drag.rowAnchor.y) * t)
        let cardAnchor = CGPoint(
            x: baseAnchor.x / max(baseWidth, 1) * drag.cardSize.width,
            y: baseAnchor.y / max(baseHeight, 1) * drag.cardSize.height)
        let width = baseWidth + (drag.cardSize.width - baseWidth) * c
        let height = baseHeight + (drag.cardSize.height - baseHeight) * c
        let anchor = CGPoint(
            x: baseAnchor.x + (cardAnchor.x - baseAnchor.x) * c, y: baseAnchor.y + (cardAnchor.y - baseAnchor.y) * c)
        let shape = RoundedRectangle(cornerRadius: 12 + 8 * c, style: .continuous)
        let fill = 1 - c * c * c
        ZStack(alignment: .topLeading) {
            switch entry {
            case .tab(let tab):
                if let favicon = model.favicon(for: tab) {
                    AppTrayRing(favicon: favicon, tileWidth: width).opacity(t)
                }
                title(model.title(for: tab), at: 36, height: height, t: t)
                glyph(width: width, height: height, t: t)
                TabFavicon(model: model, tab: tab)
                    .frame(width: 16, height: 16)
                    .offset(x: 10 + (width / 2 - 18) * t, y: (height - 16) / 2)
            case .folder(let folder):
                FolderIcon(state: .collapsed, customIcon: folder.icon, theme: theme)
                    .frame(width: FolderIcon.size.width, height: FolderIcon.size.height)
                    .frame(width: 24, height: 24)
                    .offset(x: 6, y: (height - 24) / 2)
                Text(folder.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(1)
                    .frame(width: max(drag.rowSize.width - 46, 1), height: height, alignment: .leading)
                    .offset(x: 36)
            case .splitView(let id, let tabs):
                SplitAppTrayRing(favicons: tabs.map(model.favicon(for:)), tileWidth: width).opacity(t)
                let data = model.state.splitView(id)
                if data?.title != nil || data?.icon != nil {
                    Group {
                        if let icon = data?.icon {
                            SpaceIconGlyph(icon: icon)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(theme.secondaryGlyph)
                        } else {
                            SplitViewCountBadge(model: model, count: tabs.count)
                        }
                    }
                    .frame(width: 24, height: 24)
                    .offset(x: 8.5, y: (height - 24) / 2)
                    .opacity(max(0, 1 - t * 4))
                    title(data?.title ?? "\(tabs.count) Tabs", at: 39, height: height, t: t)
                    glyph(width: width, height: height, t: t)
                } else {
                    let count = CGFloat(tabs.count)
                    let row = (drag.rowSize.width - 8 - 8.5 * (count - 1)) / count
                    let parts = SplitTileLayout.parts(tabs.count, in: drag.tileSize)
                    ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                        let i = CGFloat(index)
                        let size = 16 - 4 * t
                        let rowX = 4 + i * (row + 8.5)
                        let tileX = parts[index].midX - size / 2
                        let rowY = (drag.rowSize.height - size) / 2
                        let tileY = parts[index].midY - size / 2
                        Group {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(theme.isDark ? .white.opacity(0.07) : .black.opacity(0.08))
                                .frame(width: row, height: 28)
                                .offset(x: rowX, y: (height - 28) / 2)
                            CellGlyph(glyph: .close)
                                .frame(width: 24, height: 24)
                                .offset(x: rowX + row - 26, y: (height - 24) / 2)
                        }
                        .opacity(max(0, 1 - t * 4))
                        TabFavicon(model: model, tab: tab)
                            .scaleEffect(size / 16)
                            .frame(width: size, height: size)
                            .offset(x: rowX + 4.5 + (tileX - rowX - 4.5) * t, y: rowY + (tileY - rowY) * t)
                    }
                }
            }
        }
        .opacity(1 - c)
        .frame(width: width, height: height, alignment: .topLeading)
        .background {
            shape.fill(theme.selectedCard).opacity((1 - t) * fill)
            shape.fill(theme.selectedTile).opacity(t * fill)
        }
        .overlay { if c > 0, case .tab(let tab) = entry { pageCardContent(tab).opacity(c) } }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .opacity({ if case .splitView = entry { 0.9 } else { 0.7 + 0.3 * c } }())
        .overlay(alignment: .topLeading) {
            if let count {
                Text("\(count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 18, minHeight: 18)
                    .background(Capsule().fill(Color(nsColor: .systemRed)))
                    .offset(x: -6, y: -9)
            }
        }
        .offset(x: drag.location.x - anchor.x + depth * 6, y: drag.location.y - anchor.y + depth * 6)
    }

    private func pageCardContent(_ tab: SidebarTab) -> some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.9)
                TabFavicon(model: model, tab: tab)
                    .frame(width: 16, height: 16)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)
                Text(model.title(for: tab))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 8)
                    .frame(width: geometry.size.width)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.56)
            }
        }
    }

    private func title(_ text: String, at x: CGFloat, width: CGFloat? = nil, height: CGFloat, t: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(theme.foreground)
            .lineLimit(1)
            .frame(width: max(width ?? (drag.rowSize.width - x - 40), 1), height: height, alignment: .leading)
            .offset(x: x)
            .opacity(max(0, 1 - t * 4))
    }

    private func glyph(width: CGFloat, height: CGFloat, t: CGFloat) -> some View {
        CellGlyph(glyph: drag.glyph)
            .frame(width: 24, height: 24)
            .offset(x: width - 30, y: (height - 24) / 2)
            .opacity(max(0, 1 - t * 4))
    }
}

enum TabReorderingHaptics {
    static let key = "tabReorderingHapticsDisabled"

    static var isDisabled: Bool { UserDefaults.standard.bool(forKey: key) }
}
