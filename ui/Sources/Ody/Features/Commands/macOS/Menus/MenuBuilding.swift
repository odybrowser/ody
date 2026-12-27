import AppKit
import OdyApplication

@MainActor
protocol MenuBuilding {}

extension MenuBuilding {
    var appName: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody" }

    func submenu(_ title: String, in menu: NSMenu) -> NSMenu {
        let submenu = NSMenu(title: title)
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        menu.addItem(item)
        return submenu
    }

    func item(
        _ title: String, _ command: WindowCommand, key: String = "", modifiers: NSEvent.ModifierFlags = .command,
        id: String? = nil, priority: KeyBinding.Priority = .low
    ) -> NSMenuItem {
        let item = item(
            title, #selector(BrowserWindowController.performWindowCommand(_:)), key: key, modifiers: modifiers, id: id,
            priority: priority)
        item.windowCommand = command
        return item
    }

    func item(
        _ title: String, _ action: Selector, key: String = "", modifiers: NSEvent.ModifierFlags = .command,
        id: String? = nil, priority: KeyBinding.Priority = .low
    ) -> NSMenuItem {
        let item =
            id.map { id in
                let item = KeyBindableMenuItem(title: title, action: action, keyEquivalent: key)
                item.arcKeyBindingID = id
                item.arcKeyBindingPriority = priority
                return item
            } ?? NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        return item
    }

    func newTabItem() -> NSMenuItem {
        item("New Tab…", .commandBar(.newTab), key: "t", id: "newTab", priority: .overrideWebView)
    }
}
