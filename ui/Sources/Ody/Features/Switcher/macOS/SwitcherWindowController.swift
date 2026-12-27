import AppKit
import Carbon.HIToolbox
import OdyApplication
import OdyIdentity
import SwiftUI

@MainActor
final class SwitcherWindowController {
    private static let presentationDelay = 0.1
    private static let alternatePreviousShortcut = ARCKeyboardShortcut(key: "`", modifiers: .control)

    private let controller: SwitcherController
    private let cards: any SwitcherCards
    private let requestedAt: Date
    private let nextShortcut: ARCKeyboardShortcut?
    private let previousShortcut: ARCKeyboardShortcut?
    private weak var parent: NSWindow?
    private var window: NSWindow?
    private var monitor: Any?
    private var presentationTimer: Timer?
    private var resignObservers: [NSObjectProtocol] = []
    private var pointerWhenShown = NSPoint.zero

    init(controller: SwitcherController, cards: any SwitcherCards, requestedAt: Date, parent: NSWindow) {
        self.controller = controller
        self.cards = cards
        self.requestedAt = requestedAt
        self.parent = parent
        nextShortcut = cards.nextShortcut
        previousShortcut = cards.previousShortcut
    }

    private var shortcuts: [ARCKeyboardShortcut] {
        [nextShortcut, previousShortcut, Self.alternatePreviousShortcut].compactMap { $0 }
    }

    func beginObservingEvents() {
        let held = shortcuts.reduce(into: NSEvent.ModifierFlags()) { $0.formUnion($1.modifiers) }
        guard !NSEvent.modifierFlags.isDisjoint(with: held) else { return complete(selecting: true) }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            self?.handle(event)
            return nil
        }
        var endings: [(NSNotification.Name, AnyObject?)] = [(NSApplication.didResignActiveNotification, nil)]
        if let parent { endings.append((NSWindow.didResignKeyNotification, parent)) }
        resignObservers = endings.map { name, object in
            NotificationCenter.default.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.complete(selecting: false) }
            }
        }
        let delay = Self.presentationDelay - Date().timeIntervalSince(requestedAt)
        guard delay > 0 else { return showWindow() }
        presentationTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.showWindow() }
        }
    }

    func close() {
        presentationTimer?.invalidate()
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        resignObservers.forEach(NotificationCenter.default.removeObserver)
        resignObservers = []
        guard let window else { return }
        self.window = nil
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
    }

    private func complete(selecting: Bool) {
        presentationTimer?.invalidate()
        controller.complete(selecting: selecting)
    }

    private func handle(_ event: NSEvent) {
        guard event.type == .keyDown else {
            let modifiers = event.modifierFlags.intersection(ARCKeyboardShortcut.modifierMask)
            if !shortcuts.contains(where: { $0.modifiers == modifiers }) { complete(selecting: true) }
            return
        }
        let shortcut = ARCKeyboardShortcut(event: event)
        if let shortcut, shortcut == nextShortcut { return controller.focusAdjacent(1) }
        if let shortcut, shortcut == previousShortcut || shortcut == Self.alternatePreviousShortcut {
            return controller.focusAdjacent(-1)
        }
        switch Int(event.keyCode) {
        case kVK_RightArrow: controller.focusAdjacent(1)
        case kVK_LeftArrow: controller.focusAdjacent(-1)
        case kVK_Escape: complete(selecting: false)
        case kVK_ANSI_W: controller.closeFocused()
        default: break
        }
    }

    private func showWindow() {
        guard window == nil, let parent else { return }
        let window = NSWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.animationBehavior = .none
        window.appearance = parent.appearance
        window.contentView = NSHostingView(
            rootView: SwitcherView(controller: controller, cards: cards) { [weak self] in self?.hover($0) })
        self.window = window
        pointerWhenShown = NSEvent.mouseLocation
        layOut()
        parent.addChildWindow(window, ordered: .above)
    }

    private func hover(_ id: ContentID) {
        if NSEvent.mouseLocation != pointerWhenShown { controller.focus(id) }
    }

    private func layOut() {
        guard let window, let parent else { return }
        let count = withObservationTracking {
            controller.switcher?.shown.count ?? 0
        } onChange: { [weak self] in
            Task { @MainActor in self?.layOut() }
        }
        let insets = SwitcherView.shadowInsets
        var panel = NSRect(
            origin: .zero,
            size: NSSize(width: SwitcherView.width(itemCount: count), height: SwitcherView.height))
        panel.origin = NSPoint(x: parent.frame.midX - panel.width / 2, y: parent.frame.midY - panel.height / 2)
        if let screen = parent.screen?.frame {
            panel.origin.x = max(screen.minX, min(panel.minX, screen.maxX - panel.width))
            panel.origin.y = max(screen.minY, min(panel.minY, screen.maxY - panel.height))
        }
        let frame = NSRect(
            x: panel.minX - insets.leading, y: panel.minY - insets.bottom,
            width: panel.width + insets.leading + insets.trailing,
            height: panel.height + insets.top + insets.bottom)
        window.setFrame(frame, display: true)
    }
}
