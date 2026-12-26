import AppKit
import ODK

@MainActor
enum CommandBarActions {
    static func snapshot(for facts: CommandActionFacts) -> [CommandAction] {
        var actions: [CommandAction] = []
        if let mainMenu = NSApp.mainMenu {
            collectMenuItems(in: mainMenu, into: &actions)
        }
        return actions + builtIn(for: facts)
    }

    static func menuItem(withTypeTravelID id: String) -> NSMenuItem? {
        guard let mainMenu = NSApp.mainMenu else { return nil }
        return findMenuItem(withTypeTravelID: id, in: mainMenu)
    }

    private static func findMenuItem(withTypeTravelID id: String, in menu: NSMenu) -> NSMenuItem? {
        for item in menu.items {
            if item.arcTypeTravelInfo?.id == id { return item }
            if let submenu = item.submenu, let found = findMenuItem(withTypeTravelID: id, in: submenu) {
                return found
            }
        }
        return nil
    }

    private static func collectMenuItems(in menu: NSMenu, into actions: inout [CommandAction]) {
        for item in menu.items {
            if let submenu = item.submenu {
                if submenu.title != "Extensions" { collectMenuItems(in: submenu, into: &actions) }
                continue
            }
            guard let info = item.arcTypeTravelInfo, let action = item.action else { continue }
            guard isEnabled(item, action: action, allowWhenHidden: info.allowWhenHidden) else { continue }
            let title = info.titleOverride ?? item.title
            actions.append(
                CommandAction(
                    id: info.id, kind: .menuItem(id: info.id), title: title, icon: info.icon, triggers: info.triggers,
                    bump: info.bump, shortcut: item.keyboardShortcut))
        }
    }

    private static func isEnabled(_ item: NSMenuItem, action: Selector, allowWhenHidden: Bool) -> Bool {
        guard let target = NSApp.target(forAction: action, to: item.target, from: item) else { return false }
        let valid: Bool
        if let validator = target as? NSMenuItemValidation {
            valid = validator.validateMenuItem(item)
        } else if let validator = target as? NSUserInterfaceValidations {
            valid = validator.validateUserInterfaceItem(item)
        } else {
            valid = item.isEnabled
        }
        if !valid { return false }
        return allowWhenHidden || !item.isHidden
    }
}
