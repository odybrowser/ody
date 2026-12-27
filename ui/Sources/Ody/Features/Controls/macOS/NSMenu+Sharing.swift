import AppKit
import OdyApplication

private protocol SharingServiceList {
    static func sharingServices(forItems items: [Any]) -> [NSSharingService]
}

extension NSSharingService: SharingServiceList {}

extension NSMenu {
    static func sharing(_ url: URL) -> NSMenu {
        let shared = url.withTrackingRemoved.url
        let menu = NSMenu()
        for service in (NSSharingService.self as SharingServiceList.Type).sharingServices(forItems: [shared]) {
            let item = MenuActionItem(service.menuItemTitle) { service.perform(withItems: [shared]) }
            item.image = service.image
            menu.addItem(item)
        }
        return menu
    }
}

extension NSMenuItem {
    func shortcut(_ key: String, _ modifiers: NSEvent.ModifierFlags) {
        keyEquivalent = key
        keyEquivalentModifierMask = modifiers
    }

    static func alternate(_ item: NSMenuItem) -> NSMenuItem {
        item.keyEquivalentModifierMask = .option
        item.isAlternate = true
        return item
    }
}
