import AppKit
import Observation
import OdyApplication
import OdyIdentity

@MainActor
@Observable
final class SidebarChrome {
    private(set) var mode: SidebarMode
    private(set) var width: CGFloat
    @ObservationIgnored private let window: WindowID?

    init(window: WindowID?) {
        self.window = window
        let saved = SidebarChromePreferences.read(window)
        mode = saved.sidebarMode
        width = saved.sidebarWidth
    }

    func setMode(_ wanted: SidebarMode) {
        guard wanted != mode else { return }
        mode = wanted
        save()
    }

    func setWidth(_ wanted: CGFloat) {
        guard wanted != width else { return }
        width = wanted
        save()
    }

    func forget() {
        SidebarChromePreferences.forget(window)
    }

    private func save() {
        var value = SidebarViewPreferences()
        value.sidebarMode = mode
        value.sidebarWidth = width
        SidebarChromePreferences.write(value, for: window)
    }
}

enum SidebarChromePreferences {
    private static let key = "sidebarChrome"
    private static let latest = "latest"

    static func read(_ window: WindowID?) -> SidebarViewPreferences {
        let saved = all
        var value = SidebarViewPreferences()
        guard let entry = window.flatMap({ saved[$0.rawValue.uuidString] }) ?? saved[latest] else { return value }
        if let mode = (entry["mode"] as? String).flatMap(SidebarMode.init) { value.sidebarMode = mode }
        if let width = entry["width"] as? Double { value.sidebarWidth = width }
        return value
    }

    static func write(_ value: SidebarViewPreferences, for window: WindowID?) {
        var saved = all
        let entry: [String: Any] = ["mode": value.sidebarMode.rawValue, "width": Double(value.sidebarWidth)]
        saved[latest] = entry
        if let window { saved[window.rawValue.uuidString] = entry }
        UserDefaults.standard.set(saved, forKey: key)
    }

    static func forget(_ window: WindowID?) {
        guard let window else { return }
        var saved = all
        guard saved.removeValue(forKey: window.rawValue.uuidString) != nil else { return }
        UserDefaults.standard.set(saved, forKey: key)
    }

    private static var all: [String: [String: Any]] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: [String: Any]] ?? [:]
    }
}
