import AppKit

@MainActor
enum AppAppearance {
    static let key = "appearance"

    static func restore() {
        let name = UserDefaults.standard.string(forKey: key).map { NSAppearance.Name($0) }
        NSApplication.shared.appearance = name.flatMap(NSAppearance.init(named:))
    }

    static func set(_ name: NSAppearance.Name?) {
        NSApplication.shared.appearance = name.flatMap(NSAppearance.init(named:))
        if let name {
            UserDefaults.standard.set(name.rawValue, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    static var current: NSAppearance.Name? { NSApplication.shared.appearance?.name }
}
