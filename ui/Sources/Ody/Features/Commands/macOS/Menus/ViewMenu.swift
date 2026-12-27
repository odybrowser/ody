import AppKit
import OdyApplication

@MainActor
struct ViewMenu: MenuBuilding {
    func add(to menu: NSMenu) {
        let view = submenu("View", in: menu)
        let appearance = submenu("Appearance", in: view)
        let header = NSMenuItem(title: "Websites will use:", action: nil, keyEquivalent: "")
        header.isEnabled = false
        appearance.addItem(header)
        appearance.addItem(
            item("Automatic", #selector(ApplicationDelegate.setAutomaticAppearance(_:))).typeTravel(
                "automaticMode", icon: "sparkles", title: "Switch to Automatic Appearance",
                triggers: ["Switch to Automatic Appearance", "Switch Automatic Mode", "Automatic Mode"]))
        appearance.addItem(
            item("Light", #selector(ApplicationDelegate.setLightAppearance(_:))).typeTravel(
                "lightMode", icon: "sun.max", title: "Switch to Light Mode",
                triggers: ["Switch to Light Mode", "Switch Light Mode", "Light Mode"]))
        appearance.addItem(
            item("Dark", #selector(ApplicationDelegate.setDarkAppearance(_:))).typeTravel(
                "darkMode", icon: "moon.stars.fill", title: "Switch to Dark Mode",
                triggers: ["Switch to Dark Mode", "Switch Dark Mode", "Dark Mode", "Night Mode"]))
        view.addItem(.separator())
        view.addItem(
            item(
                "Show/Hide Sidebar", .outline(.toggleSidebar), key: "s",
                id: "showSidebar", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "toggleSidebar", icon: "sidebar.left", triggers: ["Toggle Sidebar", "Show Sidebar", "Hide Sidebar"],
                bump: 0.5))
        view.addItem(
            item(
                "Show/Hide Toolbar", #selector(ApplicationDelegate.toggleToolbar(_:)), key: "d",
                modifiers: [.command, .shift], id: "toggleToolbar", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "toggleToolbar", icon: "rectangle.topthird.inset.filled",
                triggers: ["Toggle Hide Show Toolbar", "Show Toolbar", "Hide Toolbar"]))
        view.addItem(
            item("Collapse Pinned Tabs", .outline(.togglePinnedSection)).typeTravel(
                "collapsePinnedSection", icon: "chevron.right",
                triggers: [
                    "Collapse Pinned Tabs", "Expand Pinned Tabs", "Hide Pinned Tabs", "Show Pinned Tabs",
                    "Pinned",
                ]))
        let reveal = item(
            "Reveal Current Tab", .outline(.focusSidebar), key: " ", modifiers: .control,
            id: "focusSidebar", priority: .promptAfterConsumedByWebView
        ).typeTravel("focusSidebar", icon: "sidebar.left", bump: 0.5, allowWhenHidden: true)
        reveal.isHidden = true
        reveal.allowsKeyEquivalentWhenHidden = true
        view.addItem(reveal)
        view.addItem(.separator())
        view.addItem(
            item("Stop Loading", .navigation(.stop), key: ".", id: "stopLoading"))
        view.addItem(
            item("Refresh the Page", .navigation(.reload), key: "r", id: "reloadPage")
                .typeTravel("reloadPage", icon: "arrow.clockwise", triggers: ["Reload Page"]))
        view.addItem(
            item(
                "Force Refresh the Page", .navigation(.forceReload), key: "r",
                modifiers: [.command, .shift], id: "forceReloadPage"
            ).typeTravel("forceReloadPage", icon: "arrow.clockwise", triggers: ["Force Reload", "Force Refresh"]))
        view.addItem(
            item(
                "Clear Cookies and Refresh", .navigation(.clearCookiesAndRefresh),
                id: "clearCookies"
            ).typeTravel("clearCookies", icon: "trash", triggers: ["Clear Cookies"]))
        view.addItem(
            item("Clear Cache and Refresh", .navigation(.clearCacheAndRefresh))
                .typeTravel("clearCache", icon: "trash", triggers: ["Clear Cache"]))
        view.addItem(.separator())
        SplitViewMenuItems().add(to: view)

        view.addItem(.separator())
        let zoomIn = WindowCommand.navigation(.zoom(.in))
        let zoomOut = WindowCommand.navigation(.zoom(.out))
        let zoomAlternates = [
            item("Zoom In", zoomIn, key: "="), item("Zoom Out", zoomOut, key: "-", modifiers: [.command, .shift]),
        ]
        for alternate in zoomAlternates {
            alternate.isHidden = true
            alternate.allowsKeyEquivalentWhenHidden = true
        }
        view.addItem(
            item("Zoom to Actual Size", .navigation(.zoom(.reset)), key: "0", id: "resetZoom")
                .typeTravel("actualSize", icon: "magnifyingglass", triggers: ["Reset Zoom"]))
        view.addItem(
            item("Zoom In", zoomIn, key: "+", id: "zoomIn").typeTravel("zoomIn", icon: "plus.magnifyingglass"))
        view.addItem(zoomAlternates[0])
        view.addItem(
            item("Zoom Out", zoomOut, key: "-", id: "zoomOut").typeTravel("zoomOut", icon: "minus.magnifyingglass"))
        view.addItem(zoomAlternates[1])
        view.addItem(.separator())
        view.addItem(
            item("Cast", .navigation(.cast), id: "cast")
                .typeTravel("cast", icon: "rectangle.portrait.and.arrow.right.fill"))
        view.addItem(.separator())
        DeveloperMenu().add(to: view)
        view.addItem(.separator())
        view.addItem(
            item(
                "Enter/Exit Full Screen", #selector(NSWindow.toggleFullScreen(_:)), key: "f",
                modifiers: [.command, .control], id: "fullscreen", priority: .promptAfterConsumedByWebView
            ).typeTravel(
                "togglefullscreen", icon: "arrow.up.left.and.arrow.down.right",
                triggers: ["Enter Full Screen", "Exit Full Screen", "Full Screen", "Toggle Full Screen"]))
        let exit = item(
            "Exit", .peek(.exit), key: "\u{1B}", modifiers: [], id: "exit",
            priority: .promptAfterConsumedByWebView)
        exit.isHidden = true
        exit.allowsKeyEquivalentWhenHidden = true
        view.addItem(exit)
    }
}
