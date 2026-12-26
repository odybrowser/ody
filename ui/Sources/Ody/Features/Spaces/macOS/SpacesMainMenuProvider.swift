import AppKit
import Observation
import OdyApplication

@MainActor
final class SpacesMainMenuProvider {
    private let menu: NSMenu
    private let anchor: NSMenuItem
    private let keyBindings: KeyBindingsClient
    private let spaceNames: () -> [String]
    private var items: [NSMenuItem] = []
    private var names: [String]?

    init(
        menu: NSMenu, after anchor: NSMenuItem, keyBindings: KeyBindingsClient, spaceNames: @escaping () -> [String]
    ) {
        self.menu = menu
        self.anchor = anchor
        self.keyBindings = keyBindings
        self.spaceNames = spaceNames
        observeSpaces()
    }

    static func bindingID(for position: Int) -> String { "space\(position)" }

    static func position(of identifier: String) -> Int? {
        identifier.hasPrefix("space") ? Int(identifier.dropFirst(5)) : nil
    }

    private func observeSpaces() {
        let names = withObservationTracking {
            spaceNames()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeSpaces() }
        }
        guard names != self.names else { return }
        self.names = names
        updateItems(names)
    }

    private func updateItems(_ names: [String]) {
        let client = keyBindings
        for position in stride(from: items.count, to: names.count, by: -1) {
            client.unregisterAction(Self.bindingID(for: position))
        }
        items.forEach(menu.removeItem)
        let start = menu.index(of: anchor) + 1
        items = names.enumerated().map { offset, name in
            let position = offset + 1
            let id = Self.bindingID(for: position)
            client.registerAction(
                KeyBindableAction(identifier: id, name: name),
                shortcut: position <= 9 ? ARCKeyboardShortcut(key: "\(position)", modifiers: .control) : nil,
                priority: .low)
            let shortcut = client.state.shortcut(for: id)
            let item = KeyBindableMenuItem(
                title: name, action: #selector(BrowserWindowController.performWindowCommand(_:)),
                keyEquivalent: shortcut?.menuKeyEquivalent ?? "")
            item.keyEquivalentModifierMask = shortcut?.modifiers ?? []
            item.arcKeyBindingID = id
            item.windowCommand = .spaces(.show(offset))
            menu.insertItem(item, at: start + offset)
            return item
        }
    }
}
