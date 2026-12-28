import AppKit
import Carbon.HIToolbox
import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class KeyConsumption {
    private var escaping: Set<UUID> = []
    private weak var queued: NSMenuItem?
    private let front: WindowFront
    private let pages: WindowPages
    private let peek: PeekController
    private let toasts: ToastCenter
    private let bindings: KeyBindingsClient

    init(front: WindowFront, pages: WindowPages, peek: PeekController, toasts: ToastCenter, bindings: KeyBindingsClient)
    {
        self.front = front
        self.pages = pages
        self.peek = peek
        self.toasts = toasts
        self.bindings = bindings
        toasts.dismissed = { [weak self] in self?.queued = nil }
    }

    func consumed(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, type: KeyEventType, by page: UUID) {
        guard pages.shown?.id == page || front.page?.id == page else { return }
        if keyCode == kVK_Escape {
            if type == .rawKeyDown { escaping.insert(page) }
            if type == .char {
                peek.escapePressed(
                    consumedKeyDown: escaping.remove(page) != nil,
                    isEditingText: pages.page(page)?.isTextFieldActive == true, by: PageID(page))
            }
            return
        }
        guard type == .rawKeyDown, !modifiers.isDisjoint(with: ARCKeyboardShortcut.modifierMask),
            let shortcut = ARCKeyboardShortcut(keyCode: keyCode, modifiers: modifiers),
            let binding = bindings.state.shortcutToBinding[shortcut],
            binding.priority == .promptAfterConsumedByWebView,
            let item = NSApplication.shared.mainMenu?.firstItem(with: shortcut)
        else { return }
        item.menu?.update()
        guard item.isEnabled else { return }
        if queued === item {
            queued = nil
            if let action = item.action { NSApplication.shared.sendAction(action, to: item.target, from: item) }
            return
        }
        toasts.present(
            .webContentConsumedHotkey(binding.id, keys: shortcut.symbols.joined(), title: item.title),
            at: .windowContent(page))
        queued = item
    }
}
