import AppKit
import OdyApplication

@MainActor
struct HelpMenu: MenuBuilding {
    func add(to menu: NSMenu) -> NSMenu {
        let help = submenu("Help", in: menu)
        help.addItem(
            item("Restore Data", #selector(ApplicationDelegate.restoreData(_:)))
                .typeTravel("restoreData", icon: "opticaldiscdrive", triggers: ["Restore", "Backup"]))
        help.addItem(.separator())
        let troubleshooting = submenu("Troubleshooting", in: help)
        troubleshooting.addItem(
            item("Open Task Manager", .developer(.taskManager)).typeTravel(
                "openTaskManager", icon: "exclamationmark.triangle",
                triggers: ["Task", "Manager", "Task Manager", "Cpu", "Memory: RAM"]))
        troubleshooting.addItem(.separator())
        troubleshooting.addItem(
            item("Reveal \(appName) Data", .developer(.revealData))
                .typeTravel("revealArcData", icon: "list.clipboard", bump: 0.1))
        troubleshooting.addItem(
            item("Copy \(appName) Info", .developer(.copyInfo))
                .typeTravel("copyArcInfo", icon: "list.clipboard", bump: 0.1))
        return help
    }
}
