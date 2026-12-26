import AppKit
import SwiftUI

final class WindowContentGrabber: NSView {
    static let key = "contentWindowDraggingEnabled"

    private enum DragState: Equatable {
        case inactive
        case beganInValidState
        case committed(CGSize)
    }

    var hasContent = true
    var allowsDrag: () -> Bool = { true }
    private var monitor: Any?
    private var dragState = DragState.inactive {
        didSet { updateMonitor() }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { dragState = .inactive }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let event = NSApp.currentEvent, event.type == .leftMouseDown || event.type == .leftMouseDragged,
            super.hitTest(point) === self
        else { return nil }
        if event.type == .leftMouseDown {
            dragState = canDrag(event) ? .beganInValidState : .inactive
            return hasContent ? nil : self
        }
        if !canDrag(event) { dragState = .inactive }
        switch dragState {
        case .inactive: return nil
        case .beganInValidState: window?.performDrag(with: event)
        case .committed: break
        }
        dragState = .committed(.zero)
        return self
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 { window?.performTitleBarDoubleClickAction() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard canDrag(event) else { return }
        window?.performDrag(with: event)
        dragState = .committed(.zero)
    }

    private func canDrag(_ event: NSEvent) -> Bool {
        guard NSCursor.current === NSCursor.arrow else { return false }
        guard event.type == .leftMouseDown else { return true }
        let modifiers = event.modifierFlags.intersection([.shift, .control, .option, .command])
        return (modifiers.isEmpty || modifiers == .option) && allowsDrag()
    }

    private func updateMonitor() {
        guard case .committed = dragState else {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            return
        }
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseUp, .leftMouseDragged]) { [weak self] event in
            MainActor.assumeIsolated { self?.passesDuringDrag(event) ?? true } ? event : nil
        }
    }

    private func passesDuringDrag(_ event: NSEvent) -> Bool {
        guard event.window === window, !isHidden, case .committed(let distance) = dragState else { return true }
        if event.type == .leftMouseDragged {
            dragState = .committed(
                CGSize(width: distance.width + abs(event.deltaX), height: distance.height + abs(event.deltaY)))
            return false
        }
        dragState = .inactive
        return hypot(distance.width, distance.height) <= 1
    }
}

extension View {
    func windowContentGrabber(
        hasContent: Bool, enabled: Bool = true, barHeight: CGFloat, allowsDrag: @escaping () -> Bool
    ) -> some View {
        overlay(alignment: .topLeading) {
            if enabled {
                WindowContentGrabberStrip(hasContent: hasContent, allowsDrag: allowsDrag)
                    .frame(height: max(0, 60 - barHeight))
                    .padding(.trailing, 14)
            }
        }
    }
}

private struct WindowContentGrabberStrip: View {
    let hasContent: Bool
    let allowsDrag: () -> Bool
    @AppStorage(WindowContentGrabber.key) private var isEnabled = true

    var body: some View {
        if isEnabled { Grabber(hasContent: hasContent, allowsDrag: allowsDrag) }
    }

    private struct Grabber: NSViewRepresentable {
        let hasContent: Bool
        let allowsDrag: () -> Bool

        func makeNSView(context: Context) -> WindowContentGrabber { WindowContentGrabber() }

        func updateNSView(_ view: WindowContentGrabber, context: Context) {
            view.hasContent = hasContent
            view.allowsDrag = allowsDrag
        }
    }
}
