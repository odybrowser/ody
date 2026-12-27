import AppKit
import Observation
import OdyApplication
import OdyDomain
import SwiftUI

extension WindowLayoutController {
    func observeSpaceStyleEditor() {
        let spaceID = withObservationTracking {
            model.features.spaces.styling.flatMap { $0.origin == .sidebar ? $0.space.rawValue : nil }
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeSpaceStyleEditor() }
        }
        updateSpaceStyleEditorPopover(for: spaceID)
    }

    func updateSpaceStyleEditorPopover(for presentation: UUID?) {
        guard presentation != spaceStyleEditorPopover?.spaceID else { return }
        toolTipController.dismiss()
        if let shown = spaceStyleEditorPopover {
            spaceStyleEditorPopover = nil
            shown.popover.close(notifying: false)
        }
        trackPointer()
        guard let spaceID = presentation, let window = view.window else { return }
        let popover = SpaceStyleEditorPopover(
            hidesArrow: true, pageView: { [weak model] in model?.features.chrome.frontPage?.view },
            onClose: { [weak self] in
                self?.spaceStyleEditorPopover = nil
                self?.model.features.spaces.dismissStyleEditor()
                self?.trackPointer()
            }
        ) { WindowSpaceStyleEditorView(spaces: model.features.spaces) }
        spaceStyleEditorPopover = (spaceID, popover)
        let docked = model.sidebarMode == .anchored
        let left = docked ? 0 : Self.floatingInset
        let height = window.contentLayoutRect.height
        let pointer = min(max(window.mouseLocationOutsideOfEventStream.y, 0), height - 1)
        let rect = view.convert(NSRect(x: left, y: pointer, width: sidebarWidth, height: 1), from: nil)
        popover.show(relativeTo: rect, of: view)
    }

    func observeModel() {
        withObservationTracking {
            _ = (
                model.sidebarMode, model.librarySection, model.selectedTabID, model.selectedSpaceID, model.sidebarWidth
            )
            _ = model.permissionRequest
            _ = model.spaceIDs
            _ = model.features.spaces.creation
            _ = (model.features.commandBar.bar, model.dialog, model.extensionRequest, model.peek)
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.toolTipController.dismiss()
                self?.observeModel()
            }
        }
        peekSwipe.validate(pageID: swipeablePeekID)
        updatePages()
        updatePresentation()
    }

    func trackPointer() {
        guard let window = view.window else { return }
        var point: CGPoint?
        if window.isKeyWindow, NSApplication.shared.isActive {
            let location = window.mouseLocationOutsideOfEventStream
            point = CGPoint(x: location.x, y: view.bounds.height - location.y)
        }
        let menuBar = NSApplication.shared.mainMenu?.menuBarHeight ?? 0
        let ceiling = min((window.screen?.frame.height ?? 0) - menuBar, window.frame.maxY + 50)
        let roomAbove = ceiling - window.frame.maxY
        hover.move(
            to: point,
            in: WindowHoverTracker.Geometry(
                size: view.bounds.size,
                sidebarWidth: model.sidebarMode == .anchored && !isPreviewingGestureHiddenSidebar
                    ? sidebarWidth : sidebarPresentation == .floating ? sidebarWidth + 80 : 0,
                showsToolbar: PageToolbar.isShown, roomAbove: roomAbove > 10 ? roomAbove : 0))
        updatePresentation()
    }

    var derivedPresentation: SidebarPresentation {
        if model.sidebarMode == .anchored { return isPreviewingGestureHiddenSidebar ? .hidden : .locked }
        let floating = sidebarPresentation == .floating
        let allowTop = !PageToolbar.isShown || model.selectedTabID != nil
        let prompts = model.permissionRequest != nil && !PageToolbar.isShown
        let editsTheme = model.features.spaces.styling?.origin == .sidebar
        if hover.reveals(active: floating, allowTop: allowTop) || model.selectedTabID == nil || prompts || editsTheme
            || revealingCurrentTab != nil
        {
            return .floating
        }
        return floating && (!holds.isEmpty || model.features.commandBar.bar?.anchor != nil) ? .floating : .hidden
    }

    func rereadPointer() {
        guard let window = view.window,
            let moved = NSEvent.mouseEvent(
                with: .mouseMoved, location: window.mouseLocationOutsideOfEventStream, modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 0, pressure: 0)
        else { return }
        window.sendEvent(moved)
    }

    func updatePresentation() {
        let (old, new) = (sidebarPresentation, derivedPresentation)
        guard new != old else { return }
        toolTipController.dismiss()
        if new == .hidden { iconPickerSpaceID = nil }
        if old == .locked || new == .locked {
            sidebarPresentation = new
        } else {
            withAnimation(Self.hoverAnimation) { sidebarPresentation = new }
        }
    }
}
