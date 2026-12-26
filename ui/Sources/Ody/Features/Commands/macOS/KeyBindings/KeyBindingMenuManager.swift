import AppKit
import Observation

final class KeyBindableMenuItem: NSMenuItem {
    var arcKeyBindingID = ""
    var arcKeyBindingPriority = KeyBinding.Priority.low
}

extension NSMenu {
    func firstItem(with shortcut: ARCKeyboardShortcut) -> NSMenuItem? {
        for item in items {
            if item.keyboardShortcut == shortcut { return item }
            if let found = item.submenu?.firstItem(with: shortcut) { return found }
        }
        return nil
    }
}

@MainActor
final class KeyBindingMenuManager {
    private let menu: NSMenu
    private let client: KeyBindingsClient

    init(menu: NSMenu, client: KeyBindingsClient) {
        self.menu = menu
        self.client = client
        for item in Self.bindableItems(in: menu) {
            client.registerAction(
                KeyBindableAction(identifier: item.arcKeyBindingID, name: item.title),
                shortcut: item.keyboardShortcut, priority: item.arcKeyBindingPriority)
        }
        client.registerUserOverrides()
        applyBindings()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.1))
            applyBindings()
        }
        observeBindings()
    }

    private static func bindableItems(in menu: NSMenu) -> [KeyBindableMenuItem] {
        menu.items.flatMap { item in
            (item as? KeyBindableMenuItem).map { [$0] } ?? [] + (item.submenu.map(bindableItems(in:)) ?? [])
        }
    }

    private func observeBindings() {
        withObservationTracking {
            _ = client.state
        } onChange: { [weak self] in
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.1))
                self?.applyBindings()
                self?.observeBindings()
            }
        }
    }

    private func applyBindings() {
        for item in Self.bindableItems(in: menu) {
            guard let binding = client.state.bindings[item.arcKeyBindingID] else { continue }
            item.keyEquivalent = binding.shortcut?.menuKeyEquivalent ?? ""
            item.keyEquivalentModifierMask = binding.shortcut?.modifiers ?? []
        }
    }
}
