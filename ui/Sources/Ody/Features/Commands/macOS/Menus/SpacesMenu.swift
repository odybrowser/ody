import AppKit
import OdyApplication

@MainActor
struct SpacesMenu: MenuBuilding {
    func add(to menu: NSMenu, keyBindings: KeyBindingsClient, spaceNames: @escaping () -> [String])
        -> SpacesMainMenuProvider
    {
        let spaces = submenu("Spaces", in: menu)
        spaces.addItem(
            item("New Space…", .spaces(.new), id: "newSpace")
                .typeTravel("newSpace", icon: "plus.rectangle.portrait", triggers: ["Create New Space"]))
        spaces.addItem(
            item("Edit Theme…", .spaces(.editTheme)).typeTravel(
                "editSpaceTheme", icon: "paintbrush.pointed.fill",
                triggers: ["Theme", "Edit Theme", "Edit Space Theme"]))
        spaces.addItem(
            item("Rename Space", .spaces(.rename))
                .typeTravel("renameSpace", icon: "character.cursor.ibeam"))
        spaces.addItem(
            item("Change Profile", .spaces(.changeProfile))
                .typeTravel("changeProfile", icon: "person.fill"))
        spaces.addItem(.separator())
        spaces.addItem(
            item(
                "Next Space", .spaces(.next), key: "\u{F703}",
                modifiers: [.command, .option], id: "focusNextSpace"
            ).typeTravel("nextSpace", icon: "arrow.right.to.line", triggers: ["Focus Next Space"]))
        spaces.addItem(
            item(
                "Previous Space", .spaces(.previous), key: "\u{F702}",
                modifiers: [.command, .option], id: "focusPreviousSpace"
            ).typeTravel("previousSpace", icon: "arrow.left.to.line", triggers: ["Focus Previous Space"]))
        let spaceItems = NSMenuItem.separator()
        spaces.addItem(spaceItems)
        let provider = SpacesMainMenuProvider(
            menu: spaces, after: spaceItems, keyBindings: keyBindings, spaceNames: spaceNames)
        spaces.addItem(.separator())
        spaces.addItem(
            item(
                "Manage Spaces…", .spaces(.toggleManager), id: "openSpaceManager"
            ).typeTravel(
                "openSpaceManager", icon: "rectangle.portrait.on.rectangle.portrait",
                triggers: ["Space Management", "Organize", "Toggle Space Manager", "View Spaces"]))
        return provider
    }
}
