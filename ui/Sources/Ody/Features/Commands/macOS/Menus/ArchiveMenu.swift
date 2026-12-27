import AppKit
import OdyApplication

@MainActor
struct ArchiveMenu: MenuBuilding {
    func add(to menu: NSMenu) {
        let archive = submenu("Archive", in: menu)
        let back = WindowCommand.navigation(.back)
        let forward = WindowCommand.navigation(.forward)
        let alternates = [
            item("Go Back", back, key: "\u{F702}", id: "goBack_Alternate"),
            item("Go Forward", forward, key: "\u{F703}", id: "goForward_Alternate"),
        ]
        for alternate in alternates {
            alternate.isHidden = true
            alternate.allowsKeyEquivalentWhenHidden = true
        }
        archive.addItem(
            item("Go Back", back, key: "[", id: "goBack", priority: .overrideWebView)
                .typeTravel("back", icon: "arrow.backward", triggers: ["Go Back", "Back", "Navigate Back"]))
        archive.addItem(alternates[0])
        archive.addItem(
            item("Go Forward", forward, key: "]", id: "goForward", priority: .overrideWebView)
                .typeTravel("goForward", icon: "arrow.right", triggers: ["Go Forward", "Forward", "Navigate Forward"]))
        archive.addItem(alternates[1])
        archive.addItem(.separator())
        archive.addItem(
            item("View History", .navigation(.viewHistory), key: "y", id: "viewHistory")
                .typeTravel("history", icon: "book", triggers: ["Show History", "History"]))
        archive.addItem(
            item("View Archive…", .library(.toggleArchive), id: "viewArchive")
                .typeTravel("viewArchive", icon: "archivebox", triggers: ["Archive"]))
        archive.addItem(
            item("Clear Archive", .library(.clearArchive), id: "clearArchive")
                .typeTravel("clearArchive", icon: "archivebox", triggers: ["Clear Archive", "Delete Archive"]))
    }
}
