import AppKit

@MainActor
struct ApplicationMenu: MenuBuilding {
    func add(to menu: NSMenu, application: NSApplication) {
        let app = submenu(appName, in: menu)
        app.addItem(
            item("About \(appName)", #selector(ApplicationDelegate.showAbout(_:)))
                .typeTravel("aboutArc", icon: "book.closed"))
        app.addItem(.separator())
        app.addItem(
            item("Settings…", #selector(ApplicationDelegate.showPreferences(_:)), key: ",", id: "viewPreferences"))
        app.addItem(
            item("Set as Default Browser", #selector(ApplicationDelegate.setAsDefaultBrowser(_:)), key: "♡")
                .typeTravel("defaultBrowser", icon: "heart", triggers: ["Default Browser"]))
        app.addItem(.separator())
        app.addItem(item("Import from Another Browser…", #selector(ApplicationDelegate.importBrowserData(_:))))
        app.addItem(
            item("Check for Updates…", #selector(ApplicationDelegate.checkForUpdates(_:)))
                .typeTravel("checkForUpdates", icon: "sparkles", triggers: ["Download", "Update", "Check for Updates"]))
        app.addItem(.separator())
        application.servicesMenu = submenu("Services", in: app)
        app.addItem(.separator())
        app.addItem(
            item(
                "Hide \(appName)", #selector(NSApplication.hide(_:)), key: "h", id: "hideArc",
                priority: .overrideWebView
            ).typeTravel("hideArc", icon: "macwindow", triggers: ["Hide \(appName)", "Hide Arc"]))
        app.addItem(
            item(
                "Hide Other Windows", #selector(NSApplication.hideOtherApplications(_:)), key: "h",
                modifiers: [.command, .option], id: "hideOthers"
            ).typeTravel("hideOthers", icon: "macwindow", triggers: ["Hide Others"]))
        app.addItem(
            item("Show All", #selector(NSApplication.unhideAllApplications(_:)))
                .typeTravel("showAll", icon: "book"))
        app.addItem(.separator())
        app.addItem(
            item(
                "Quit \(appName)", #selector(ApplicationDelegate.quit(_:)), key: "q", id: "quitArc",
                priority: .overrideWebView
            ).typeTravel("quitArc", icon: "hand.wave", triggers: ["Quit App"]))
    }
}
