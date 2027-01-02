import AppKit
import SwiftUI

@MainActor
final class CaptureCanvasFocus {
    fileprivate weak var view: NSView?

    func take() {
        if let view { view.window?.makeFirstResponder(view) }
    }
}

struct CaptureCanvasInput: NSViewRepresentable {
    enum Key { case delete, duplicate, copy, cut, paste, undo, redo, finish, cancel }

    struct Events {
        var press: (_ at: CGPoint, _ flags: NSEvent.ModifierFlags, _ clicks: Int, _ panning: Bool) -> Void
        var drag: (_ to: CGPoint, _ flags: NSEvent.ModifierFlags) -> Void
        var release: () -> Void
        var cursor: (_ at: CGPoint, _ panning: Bool) -> NSCursor
        var key: (Key) -> Bool
    }

    let focus: CaptureCanvasFocus
    let events: Events

    func makeNSView(context: Context) -> InputView { InputView() }

    func updateNSView(_ view: InputView, context: Context) {
        view.events = events
        focus.view = view
    }

    final class InputView: NSView {
        var events: Events?
        private var holdsSpace = false
        private var last = CGPoint.zero
        private var pressed = false

        override var isFlipped: Bool { true }
        override var acceptsFirstResponder: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
        }

        override func resignFirstResponder() -> Bool {
            holdsSpace = false
            return super.resignFirstResponder()
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(
                NSTrackingArea(
                    rect: .zero, options: [.mouseMoved, .cursorUpdate, .activeInKeyWindow, .inVisibleRect],
                    owner: self))
        }

        private func point(_ event: NSEvent) -> CGPoint {
            last = convert(event.locationInWindow, from: nil)
            return last
        }

        private func showCursor() { events?.cursor(last, holdsSpace).set() }

        override func cursorUpdate(with event: NSEvent) {
            _ = point(event)
            showCursor()
        }

        override func mouseMoved(with event: NSEvent) {
            _ = point(event)
            showCursor()
        }

        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            pressed = true
            events?.press(point(event), event.modifierFlags, event.clickCount, holdsSpace)
        }

        override func mouseDragged(with event: NSEvent) {
            events?.drag(point(event), event.modifierFlags)
        }

        override func mouseUp(with event: NSEvent) {
            pressed = false
            events?.release()
            showCursor()
        }

        override func flagsChanged(with event: NSEvent) {
            if pressed { events?.drag(last, event.modifierFlags) } else { super.flagsChanged(with: event) }
        }

        override func keyDown(with event: NSEvent) {
            let key: Key
            switch event.keyCode {
            case 49:
                holdsSpace = true
                showCursor()
                return
            case 51, 117: key = .delete
            case 36, 76: key = .finish
            case 53: key = .cancel
            default: return super.keyDown(with: event)
            }
            if events?.key(key) != true { super.keyDown(with: event) }
        }

        override func keyUp(with event: NSEvent) {
            guard event.keyCode == 49 else { return super.keyUp(with: event) }
            holdsSpace = false
            showCursor()
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard window?.firstResponder === self else { return super.performKeyEquivalent(with: event) }
            let key: Key
            switch (event.modifierFlags.intersection(.deviceIndependentFlagsMask), event.charactersIgnoringModifiers) {
            case (.command, "z"): key = .undo
            case ([.command, .shift], "z"), ([.command, .shift], "Z"): key = .redo
            case (.command, "d"): key = .duplicate
            case (.command, "c"): key = .copy
            case (.command, "x"): key = .cut
            case (.command, "v"): key = .paste
            default: return super.performKeyEquivalent(with: event)
            }
            return events?.key(key) == true || super.performKeyEquivalent(with: event)
        }
    }
}
