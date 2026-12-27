import AppKit
import OdyApplication

@MainActor
struct WindowMenu: MenuBuilding {
    func add(to menu: NSMenu) -> NSMenu {
        let window = submenu("Window", in: menu)
        window.addItem(item("Stay On Top", .chrome(.toggleStayOnTop)))
        window.addItem(
            item(
                "Minimize Window", #selector(NSWindow.performMiniaturize(_:)), key: "m", id: "minimize",
                priority: .overrideWebView
            ).typeTravel("minimize", icon: "arrow.down.right.and.arrow.up.left"))
        window.addItem(item("Zoom", #selector(NSWindow.performZoom(_:))))
        window.addItem(.separator())
        window.addItem(
            item(
                "View Library", .library(.toggle), key: "l",
                modifiers: [.command, .shift], id: "viewLibrary"
            ).typeTravel("openLibrary", icon: "archivebox", triggers: ["Library"]))
        window.addItem(
            item(
                "View Downloads", .library(.toggleDownloads), key: "j",
                modifiers: [.command, .shift], id: "viewDownloads"
            ).typeTravel("openDownloads", icon: "arrow.down.circle", triggers: ["Downloads"]))
        window.addItem(
            item("View Media…", .library(.viewMedia)).typeTravel(
                "viewScreenshotsAndCaptures", icon: "photo.on.rectangle.angled",
                triggers: ["Screenshots", "Captures", "Videos", "Media"]))
        window.addItem(.separator())
        window.addItem(item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:))))
        return window
    }
}
