import AppKit

@MainActor
final class MainMenu: MenuBuilding {
    private let extensionsMenu = ExtensionsMenu()
    private var keyBindingMenuManager: KeyBindingMenuManager?
    private var spacesMainMenuProvider: SpacesMainMenuProvider?

    func install(in application: NSApplication, keyBindings: KeyBindingsClient, spaceNames: @escaping () -> [String]) {
        let menu = NSMenu()
        ApplicationMenu().add(to: menu, application: application)
        FileMenu().add(to: menu)
        EditMenu().add(to: menu)
        ViewMenu().add(to: menu)
        spacesMainMenuProvider = SpacesMenu().add(to: menu, keyBindings: keyBindings, spaceNames: spaceNames)
        TabsMenu().add(to: menu)
        ArchiveMenu().add(to: menu)
        submenu("Extensions", in: menu).delegate = extensionsMenu
        application.windowsMenu = WindowMenu().add(to: menu)
        application.helpMenu = HelpMenu().add(to: menu)
        application.mainMenu = menu
        keyBindingMenuManager = KeyBindingMenuManager(menu: menu, client: keyBindings)
    }
}
