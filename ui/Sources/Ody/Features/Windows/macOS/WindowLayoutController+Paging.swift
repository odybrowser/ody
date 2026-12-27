import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

extension WindowLayoutController {
    func scrollingShouldBegin(_ event: NSEvent) -> Bool {
        guard model.features.spaces.creation?.phase != .animating, spaceCreationFade == nil else { return false }
        if isOverSidebar(event) { return true }
        return libraryProgress != 0 && !(swipeablePeekID != nil && isOverPeekContent(event))
    }

    func isOverSidebar(_ event: NSEvent) -> Bool {
        let point = CGPoint(x: event.locationInWindow.x, y: view.bounds.height - event.locationInWindow.y)
        let inset = sidebarPresentation == .floating ? Self.floatingInset : 0
        let sidebar = CGRect(x: 0, y: 0, width: sidebarWidth, height: view.bounds.height - 2 * inset)
        return sidebarPresentation != .hidden && sidebar.offsetBy(dx: inset, dy: inset).contains(point)
    }

    func isOverPeekContent(_ event: NSEvent) -> Bool {
        guard !isOverSidebar(event) else { return false }
        if model.showingArchive || libraryProgress == 0 { return true }
        let libraryWidth = libraryWidth(for: model.librarySection ?? model.lastLibrarySection)
        return event.locationInWindow.x >= libraryWidth * libraryProgress
    }

    var swipeablePeekID: UUID? {
        guard let peek = model.peek, model.features.commandBar.bar == nil, model.dialog == nil,
            model.extensionRequest == nil,
            viewIfLoaded?.window?.attachedSheet == nil
        else { return nil }
        return peek.id
    }

    func handlePeekSwipe(_ event: NSEvent) -> Bool {
        let id = swipeablePeekID
        return peekSwipe.handle(event, pageID: id, startsInContent: isOverPeekContent(event)) { [weak self] in
            guard let self else { return }
            if let id, swipeablePeekID == id { model.features.peek.close(animated: false) } else { peekSwipe.cancel() }
        }
    }

    var sidebarScrollOffset: CGFloat {
        CGFloat(leadingSpace) * sidebarWidth + max(pagerPosition - Self.homeWidth, 0)
    }

    var sidebarPages: [WindowLayoutPage] {
        var pages = model.spaceIDs.map(WindowLayoutPage.space)
        if let index = model.features.spaces.creationIndex { pages.insert(.spaceCreation, at: index) }
        return pages
    }

    var sidebarPage: CGFloat { sidebarScrollOffset / sidebarWidth }

    func dockSelectionTransition(in pages: [WindowLayoutPage]) -> (
        current: WindowLayoutPage, selection: [WindowLayoutPage: CGFloat]
    )? {
        guard pager.isAnimating, !pager.isTracking,
            let source = pager.animatedSelectionSource, case .space = source,
            let destination = pager.selectedPageID, case .space = destination,
            let from = pages.firstIndex(of: source), let to = pages.firstIndex(of: destination), from != to
        else { return nil }
        let progress = min(max((sidebarPage - CGFloat(from)) / CGFloat(to - from), 0), 1)
        return (progress < 0.5 ? source : destination, [source: 1 - progress, destination: progress])
    }

    var spaceCreationProgress: CGFloat {
        guard let index = model.features.spaces.creationIndex else { return 0 }
        return max(0, 1 - abs(sidebarPage - CGFloat(index)))
    }

    func updateDock() {
        if spaceCreationSwiped, model.features.spaces.creation != nil {
            (dockEase, dockSpaceCreationProgress) = (nil, spaceCreationProgress)
            return dockTicker.stop()
        }
        let target: CGFloat = model.features.spaces.creation == nil ? 0 : 1
        guard target != (dockEase?.to ?? dockSpaceCreationProgress) else { return }
        guard let window = view.window else { return dockSpaceCreationProgress = target }
        dockEase = (dockSpaceCreationProgress, target, CACurrentMediaTime())
        dockTicker.start(in: window) { [weak self] in
            guard let self, let ease = dockEase else { return }
            let time = CACurrentMediaTime() - ease.start
            let omega = 2 * Double.pi / 0.3
            let damped = omega * (1 - 0.9 * 0.9).squareRoot()
            let left = exp(-0.9 * omega * time) * (cos(damped * time) + 0.9 * omega / damped * sin(damped * time))
            guard abs(left * (ease.to - ease.from)) > 0.001 || time < 0.15 else {
                (dockEase, dockSpaceCreationProgress) = (nil, ease.to)
                return dockTicker.stop()
            }
            dockSpaceCreationProgress = ease.to - (ease.to - ease.from) * left
        }
    }

    var libraryProgress: CGFloat { max(Self.homeWidth - pagerPosition, 0) / Self.homeWidth }

    func updatePages() {
        let spaces = model.spaceIDs
        let sidebarPages = sidebarPages
        let index = sidebarPages.firstIndex(of: .space(model.selectedSpaceID)) ?? 0
        if model.features.spaces.creation == nil { pendingSpaceSelection = nil }
        let target: WindowLayoutPage =
            model.librarySection != nil
            ? .home
            : model.features.spaces.creation == nil
                ? .space(model.selectedSpaceID) : pendingSpaceSelection.map { .space($0) } ?? .spaceCreation
        if let id = iconPickerSpaceID, pager.isTracking || target != .space(id) { iconPickerSpaceID = nil }
        let throughHome = target == .home || pager.selectedPageID == .home
        if pager.selectedPageID != target {
            leadingSpace = throughHome ? index : 0
            if target == .home { homeOrder = spaces }
        } else if target == .home, !pager.isTracking {
            let order = spaces
            if homeOrder == nil { homeOrder = order } else if homeOrder != order { leadingSpace = 0 }
        } else if target != .home, !pager.isTracking, !pager.isAnimating {
            leadingSpace = 0
        }
        if target != .home { homeOrder = nil }
        if model.features.spaces.creation == nil, spaceCreationSwiped { spaceCreationSwiped = false }
        let home = PageSwipeController<WindowLayoutPage>.Page(id: .home, width: Self.homeWidth)
        let pages =
            [home] + sidebarPages[min(leadingSpace, sidebarPages.count)...].map { .init(id: $0, width: sidebarWidth) }
        let closing = laidOutSpaceCreation.flatMap { model.features.spaces.creation == nil ? $0 : nil }
        let shownPanel =
            pager.selectedPageID == .spaceCreation || (runningFade != nil && runningFade?.panel == nil)
        laidOutSpaceCreation = model.features.spaces.creation
        pager.setPages(pages, selecting: target, settling: Self.spaceCreationCloseSpring)
        if let closing, closing.phase == .editing, shownPanel, pager.selectedPageID == target {
            fadeSpaceCreation(SpaceCreationFade(panel: closing, themes: (.default, theme(of: target))))
            pager.select(target, animated: false, notifying: false)
        } else if target == .spaceCreation, pager.selectedPageID != target {
            if let runningFade, runningFade.panel == nil { return updateDock() }
            let space = WindowLayoutPage.space(model.selectedSpaceID)
            fadeSpaceCreation(SpaceCreationFade(panel: nil, themes: (theme(of: space), .default)))
            pager.select(space, animated: pager.selectedPageID != .home, notifying: false)
        } else if pager.selectedPageID != target {
            let settle = PageSwipeController<WindowLayoutPage>.settle
            pager.select(target, animated: true, spring: throughHome ? Self.homeSpring : settle)
        }
        if !pager.isTracking, !pager.isAnimating, restingSpaceID != model.selectedSpaceID {
            restingSpaceID = model.selectedSpaceID
        }
        updateDock()
    }
}
