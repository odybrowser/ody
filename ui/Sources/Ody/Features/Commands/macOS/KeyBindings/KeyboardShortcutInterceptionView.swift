import AppKit

final class KeyboardShortcutInterceptionView: NSView {
    private let keyBindings: KeyBindingsClient
    weak var siteControlsContent: NSView?

    init(keyBindings: KeyBindingsClient) {
        self.keyBindings = keyBindings
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let shortcut = ARCKeyboardShortcut(event: event),
            keyBindings.state.priorityToShortcuts[.overrideWebView]?.contains(shortcut) == true,
            !ARCKeyboardShortcut.shortcutsForbiddenForUsers.contains(shortcut)
        {
            return false
        }
        return super.performKeyEquivalent(with: event)
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let window, let popover = siteControlsContent?.window,
            popover !== window, popover.isVisible, frame.contains(point),
            popover.frame.contains(window.convertPoint(toScreen: superview?.convert(point, to: nil) ?? point))
        {
            return self
        }
        return super.hitTest(point)
    }
}
