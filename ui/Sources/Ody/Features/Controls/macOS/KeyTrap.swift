import SwiftUI

struct KeyTrap: NSViewRepresentable {
    let onReturn: () -> Void
    let onEscape: () -> Void

    func makeNSView(context: Context) -> TrapView { TrapView() }

    func updateNSView(_ view: TrapView, context: Context) {
        view.onReturn = onReturn
        view.onEscape = onEscape
    }

    final class TrapView: NSView {
        var onReturn: () -> Void = {}
        var onEscape: () -> Void = {}

        override var acceptsFirstResponder: Bool { true }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            window?.makeFirstResponder(self)
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func keyDown(with event: NSEvent) {
            switch event.keyCode {
            case 36, 76: onReturn()
            case 53: onEscape()
            default: super.keyDown(with: event)
            }
        }
    }
}
