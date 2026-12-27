import AppKit
import OdyApplication

@MainActor
struct DeveloperMenu: MenuBuilding {
    func add(to view: NSMenu) {
        let developer = submenu("Developer", in: view)
        developer.addItem(
            item(
                "View Source", .navigation(.viewSource), key: "u",
                modifiers: [.command, .option], id: "viewSource", priority: .promptAfterConsumedByWebView
            ).typeTravel("viewSource", icon: "curlybraces", triggers: ["View Source"]))
        let toggleDevTools = WindowCommand.developer(.toggleTools)
        developer.addItem(
            item(
                "Developer Tools", toggleDevTools, key: "i", modifiers: [.command, .option], id: "developerTools",
                priority: .promptAfterConsumedByWebView
            ).typeTravel("devTools", icon: "hammer.fill", triggers: ["Developer Tools", "Debug Tools", "Devtools"]))
        let f12 = item(
            "Developer Tools", toggleDevTools, key: "\u{F70F}", modifiers: [], id: "developerTools_Alternate",
            priority: .promptAfterConsumedByWebView)
        f12.isHidden = true
        f12.allowsKeyEquivalentWhenHidden = true
        developer.addItem(f12)
        developer.addItem(
            item(
                "Inspect Elements", .developer(.inspect), key: "c",
                modifiers: [.command, .option], id: "inspectElements", priority: .promptAfterConsumedByWebView
            ).typeTravel("inspectElements", icon: "scope", triggers: ["Inspect Element"]))
        developer.addItem(
            item(
                "JavaScript Console", .developer(.console), key: "j",
                modifiers: [.command, .option], id: "javaScriptConsole"
            ).typeTravel(
                "javaScriptConsole", icon: "terminal",
                triggers: ["Toggle console", "Console", "Javascript Console", "JS console"]))
        developer.addItem(
            item(
                "Network Inspector", .developer(.network), id: "networkInspector"
            ).typeTravel("networkInspector", icon: "wifi", triggers: ["Network Inspector"]))
        developer.addItem(
            item(
                "Toggle Developer Mode", .developer(.toggleDeveloperMode), key: "d",
                modifiers: [.control], id: "toggleDeveloperMode", priority: .promptAfterConsumedByWebView
            ).typeTravel("toggleDeveloperMode", icon: "hammer.fill", triggers: ["Developer Mode"]))
        developer.addItem(.separator())
        developer.addItem(item("Simulate Software Update", #selector(ApplicationDelegate.simulateSoftwareUpdate(_:))))
        developer.addItem(item("Simulate Time Away", #selector(ApplicationDelegate.simulateTimeAway(_:))))
    }
}
