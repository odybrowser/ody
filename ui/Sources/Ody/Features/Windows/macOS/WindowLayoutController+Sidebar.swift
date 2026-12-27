import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

extension WindowLayoutController {
    func setSidebarMode(_ mode: SidebarMode) {
        model.setSidebarMode(mode)
        trackPointer()
    }

    func toggleSidebar() {
        setSidebarMode(model.sidebarMode == .anchored ? .noChrome : .anchored)
    }

    var sidebarWidth: CGFloat { resizingWidth ?? model.sidebarWidth }

    func libraryWidth(for section: LibrarySection) -> CGFloat {
        let content = section == .spaces ? SpaceManagementSpacesPage.contentWidth(for: model.spaceIDs.count) : 0
        return max(417, min(size.width - 56, content))
    }

    func resizeSidebar(by translation: CGFloat, velocity: CGFloat) {
        toolTipController.dismiss()
        var state = resize ?? SidebarResizeState(width: model.sidebarWidth, mode: model.sidebarMode)
        let width = state.width(for: translation, velocity: velocity)
        resize = state
        if let width { resizingWidth = width }
        isPreviewingGestureHiddenSidebar = width == nil
        updatePages()
        updatePresentation()
    }

    func endSidebarResize() {
        if isPreviewingGestureHiddenSidebar {
            model.setSidebarMode(.noChrome)
        } else if let resizingWidth {
            model.setSidebarWidth(resizingWidth)
        }
        (resize, resizingWidth, isPreviewingGestureHiddenSidebar) = (nil, nil, false)
        updatePages()
        trackPointer()
    }

    func resetSidebarWidth() {
        toolTipController.dismiss()
        model.setSidebarWidth(SidebarResizeState.resetWidth)
    }

    var allowsTabPreview: Bool {
        !isPaging && sidebarPresentation != .hidden && model.features.spaces.creation == nil
            && model.librarySection == nil
            && model.peek == nil && !model.coversWindow && holds.subtracting([.sidebarPreview]).isEmpty
    }

    func showSidebarPreview(_ id: UUID, at anchor: CGRect) {
        guard sidebarPreview?.id != id, let window = view.window, window.isKeyWindow,
            holds.subtracting([.sidebarPreview]).isEmpty, !isPaging, sidebarPresentation != .hidden,
            !model.coversWindow, model.librarySection == nil
        else { return }
        if sidebarPreview == nil { model.focus.keepResponder(of: window) }
        sidebarPreviewExit?.cancel()
        sidebarPreviewFrame = .zero
        sidebarPreview = (id, anchor)
        setHold(.sidebarPreview, true)
    }

    func trackSidebarPreviewMenu(_ tracking: Bool) {
        trackingSidebarPreviewMenu = tracking
        sidebarPreviewExit?.cancel()
        if !tracking, let preview = sidebarPreview { leaveSidebarPreview(preview.id) }
    }

    func leaveSidebarPreview(_ id: UUID) {
        guard !trackingSidebarPreviewMenu, sidebarPreview?.id == id else { return }
        sidebarPreviewExit?.cancel()
        sidebarPreviewExit = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled, let self, let preview = sidebarPreview, preview.id == id,
                let location = view.window?.mouseLocationOutsideOfEventStream
            else { return }
            let point = CGPoint(x: location.x, y: size.height - location.y)
            if !preview.anchor.contains(point), !sidebarPreviewFrame.contains(point) { dismissSidebarPreview() }
        }
    }

    func dismissSidebarPreview() {
        guard sidebarPreview != nil else { return }
        sidebarPreviewExit?.cancel()
        sidebarPreview = nil
        sidebarPreviewFrame = .zero
        setHold(.sidebarPreview, false)
        model.focus.restoreResponder(in: view.window, eligible: !model.coversWindow)
    }

    func setHold(_ hold: Hold, _ held: Bool) {
        if held {
            if hold != .sidebarPreview { dismissSidebarPreview() }
            holds.insert(hold)
            toolTipController.dismiss()
        } else {
            holds.remove(hold)
        }
        updatePresentation()
    }

    func holdFloatingSidebarForWindowDrag() {
        guard sidebarPresentation == .floating, holds.insert(.windowDrag).inserted else { return }
        Task { [weak self] in
            while NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(for: .milliseconds(32))
            }
            guard let self else { return }
            holds.remove(.windowDrag)
            trackPointer()
        }
    }

    func revealCurrentTab() {
        guard model.sidebarMode != .anchored else { return }
        revealingCurrentTab?.cancel()
        revealingCurrentTab = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self else { return }
            revealingCurrentTab = nil
            trackPointer()
        }
        updatePresentation()
    }

    func dismissSidebar() {
        guard sidebarPresentation == .floating else { return }
        sidebarPresentation = .hidden
        trackPointer()
    }
}
