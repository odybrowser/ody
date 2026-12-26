import AppKit
import SwiftUI

struct WindowDragRegion: NSViewRepresentable {
    var onDragStart: (() -> Void)?

    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ view: DragView, context: Context) { view.onDragStart = onDragStart }

    final class DragView: NSView {
        var onDragStart: (() -> Void)?
        override var mouseDownCanMoveWindow: Bool { false }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return super.mouseDown(with: event) }
            if !window.isKeyWindow { window.makeKeyAndOrderFront(nil) }
            if event.clickCount == 2 {
                window.performTitleBarDoubleClickAction()
            } else {
                onDragStart?()
                window.performDrag(with: event)
            }
        }
    }
}

extension NSWindow {
    func performTitleBarDoubleClickAction() {
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "AppleActionOnDoubleClick") {
        case "Minimize": performMiniaturize(nil)
        case "None": break
        case nil where defaults.bool(forKey: "AppleMiniaturizeOnDoubleClick"): performMiniaturize(nil)
        default: performZoom(nil)
        }
    }
}
