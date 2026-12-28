import AppKit
import OdyApplication
import OdyCapture

@MainActor
struct FileMenu: MenuBuilding {
    func add(to menu: NSMenu) {
        let file = submenu("File", in: menu)
        file.addItem(newTabItem())
        file.addItem(
            item(
                "New Window", #selector(ApplicationDelegate.newWindow(_:)), key: "n", id: "newWindow",
                priority: .overrideWebView
            ).typeTravel(
                "newWindow", icon: "plus.rectangle", triggers: ["Create Window", "Copy Window", "Duplicate Window"]))
        file.addItem(
            item(
                "Blank Window", #selector(ApplicationDelegate.blankWindow(_:)), key: "n",
                modifiers: [.command, .control], id: "newBlankWindow"
            ).typeTravel("blankWindow", icon: "macwindow.on.rectangle", triggers: ["Create Window"]))
        file.addItem(
            item(
                "New Incognito Window", #selector(ApplicationDelegate.newIncognitoWindow(_:)), key: "n",
                modifiers: [.command, .shift], id: "newIncognitoWindow", priority: .overrideWebView
            ).typeTravel(
                "newIncognitoWindow", icon: "macwindow.on.rectangle",
                triggers: ["Create Incognito Window", "New Private Window", "Incognito"]))
        file.addItem(
            item(
                "New Little Ody Window", #selector(ApplicationDelegate.newLittleBrowserWindow(_:)), key: "n",
                modifiers: [.command, .option], id: "showLittleArc", priority: .overrideWebView
            ).typeTravel(
                "newLittleBrowserWindow", icon: "macwindow.on.rectangle",
                triggers: ["Quick Lookup", "Mini Window", "Floating Window", "Little Arc"]))
        file.addItem(
            item(
                "Restore Last Closed Tab", .tabs(.restoreLastClosed), key: "t",
                modifiers: [.command, .shift], id: "reopenLastClosedTab", priority: .overrideWebView
            ).typeTravel("reopenClosedTab", icon: "arrow.uturn.backward", triggers: ["Reopen Closed Tab"]))
        file.addItem(.separator())
        file.addItem(
            item(
                "Open Command Bar", .commandBar(.location), key: "l", id: "addressBar",
                priority: .overrideWebView))
        file.addItem(.separator())
        file.addItem(
            item("New Profile", .spaces(.newProfile))
                .typeTravel("newProfile", icon: "person.fill", triggers: ["Profile"]))
        file.addItem(.separator())
        file.addItem(
            item(
                "Close Window", #selector(NSWindow.closeWindow(_:)), key: "w", modifiers: [.command, .shift],
                id: "closeWindow", priority: .overrideWebView
            ).typeTravel("closeWindow", icon: "xmark.circle", triggers: ["Exit Window"]))
        file.addItem(
            item(
                "Archive Tab", .tabs(.close), key: "w", id: "archiveTab",
                priority: .overrideWebView
            ).typeTravel("archiveTab", icon: "archivebox", triggers: ["Exit Tab", "Unload", "Deselect", "Close"]))
        file.addItem(.separator())
        file.addItem(
            item("Share…", .navigation(.share), id: "share")
                .typeTravel("share", icon: "square.and.arrow.up", title: "Share URL", triggers: ["Share"]))
        file.addItem(
            item(
                "Capture…", .capture(.region), key: "2",
                modifiers: [.command, .shift], id: "capturePage", priority: .overrideWebView
            )
            .typeTravel("capturePage", icon: "camera", triggers: ["Screenshot", "Snapshot", "Cut Out"]))
        file.addItem(
            item("Capture Full Page", .capture(.fullPage), id: "captureFullPage")
                .typeTravel(
                    "captureFullPage", icon: "newspaper",
                    triggers: [
                        "Full Page Capture", "Capture Entire Page", "Screenshot Full Page", "Capture Full Page",
                        "Screenshot",
                    ]))
        file.addItem(
            item(
                "Capture in Portrait Mode", .capture(.portrait),
                id: "capturePrettyScreenshot"
            ).typeTravel("capturePrettyScreenshot", icon: "camera.macro", triggers: ["Capture Portrait", "Screenshot"]))
        file.addItem(
            item(
                "Save Page As", .navigation(.savePage), key: "s",
                modifiers: [.command, .shift], id: "savePageAs"
            ).typeTravel("save", icon: "square.and.arrow.down", triggers: ["Save Page", "Save File"]))
        file.addItem(
            item(
                "Print", .navigation(.print), key: "p", id: "printPage",
                priority: .promptAfterConsumedByWebView
            ).typeTravel("printPage", icon: "printer", triggers: ["Print Page"]))
    }
}

extension NSWindow {
    @objc func closeWindow(_ sender: Any?) { performClose(sender) }
}
