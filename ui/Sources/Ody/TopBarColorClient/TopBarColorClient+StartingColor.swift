import AppKit
import ODK

extension TopBarColorClient {
    func startingColor(for page: any Page) -> NSColor {
        appliedColor(for: page) ?? cachedColor(for: page) ?? .white
    }
}
