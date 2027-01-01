import AppKit
import SwiftUI

struct ClickAwayMonitor: NSViewRepresentable {
    let isActive: Bool
    let onClickAway: () -> Void

    func makeNSView(context: Context) -> MonitorView { MonitorView() }

    func updateNSView(_ view: MonitorView, context: Context) {
        view.onClickAway = onClickAway
        view.isActive = isActive
    }

    static func dismantleNSView(_ view: MonitorView, coordinator: ()) {
        view.isActive = false
    }

    final class MonitorView: NSView {
        var onClickAway: () -> Void = {}
        var isActive = false { didSet { if isActive != oldValue { updateMonitor() } } }
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        private func updateMonitor() {
            monitor.map(NSEvent.removeMonitor)
            monitor = nil
            guard isActive else { return }
            let presses: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
            monitor = NSEvent.addLocalMonitorForEvents(matching: presses) { [weak self] event in
                MainActor.assumeIsolated { self?.handle(event) }
                return event
            }
        }

        private func handle(_ event: NSEvent) {
            guard event.window === window, !bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            onClickAway()
        }
    }
}
