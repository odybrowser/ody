import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
final class PortraitCaptureController: NSObject, NSPopoverDelegate {
    private var popover: NSPopover?
    private var request = UUID()

    private weak var hoverAnchor: NSView?
    private var hoverTask: Task<Void, Never>?
    private var overButton = false
    private var overPreview = false

    func hover(_ inside: Bool, anchor: NSView, page: any Page, capture: CaptureController) {
        if inside && hoverAnchor !== anchor {
            cancel()
            hoverAnchor = anchor
        }
        guard hoverAnchor === anchor else { return }
        overButton = inside
        hoverTask?.cancel()
        if inside && popover == nil {
            hoverTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled, anchor.window?.isKeyWindow == true else { return }
                self?.capture(page: page, in: capture, quick: false, anchor: anchor)
            }
        } else {
            scheduleDismissal()
        }
    }

    func leave(anchor: NSView) {
        if hoverAnchor === anchor { cancel() }
    }

    func cancel() {
        hoverTask?.cancel()
        hoverAnchor = nil
        overPreview = false
        overButton = false
        request = UUID()
        popover?.close()
    }

    private func scheduleDismissal() {
        hoverTask?.cancel()
        guard hoverAnchor != nil, !overButton, !overPreview else { return }
        hoverTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(200))
            if !Task.isCancelled { self?.cancel() }
        }
    }

    func capture(page: any Page, in owner: CaptureController, quick: Bool, anchor: NSView? = nil) {
        if anchor == nil {
            cancel()
            owner.region.cancel()
        }
        let token = UUID()
        request = token
        let url = page.url
        page.snapshot { [weak self, weak page, weak owner, weak anchor] snapshot in
            guard let self, request == token, let owner, let host = owner.host, let page, page.url == url,
                page.view.window != nil, anchor?.window != nil || host.frontPage?.id == page.id
            else { return }
            guard let capture = PortraitCapture(snapshot: snapshot, page: page, colors: host.topBarColors) else {
                if anchor == nil { host.show(.failed, on: page.id) }
                return
            }
            let copy = { [weak self, weak owner, pageID = page.id] in
                self?.cancel()
                owner?.copy(capture.png(), for: pageID)
            }
            if quick {
                copy()
                return
            }
            let editor = PortraitCaptureEditor(capture: capture, copy: copy) { [weak self, weak owner] in
                self?.cancel()
                if let window = owner?.host?.window { capture.save(in: window) }
            }
            .onHover { [weak self] inside in
                self?.overPreview = inside
                self?.scheduleDismissal()
            }
            .onExitCommand { [weak self] in self?.cancel() }
            let controller = NSHostingController(rootView: editor)
            controller.sizingOptions = .preferredContentSize
            let popover = NSPopover()
            self.popover = popover
            popover.contentViewController = controller
            popover.behavior = anchor == nil ? .transient : .applicationDefined
            popover.animates = false
            popover.delegate = self
            if let anchor {
                popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
            } else {
                let view = page.view
                let edge = NSRect(
                    x: view.bounds.midX, y: view.isFlipped ? 0 : view.bounds.maxY - 1, width: 1, height: 1)
                popover.show(relativeTo: edge, of: view, preferredEdge: .minY)
            }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        if notification.object as? NSPopover === popover { popover = nil }
    }
}
