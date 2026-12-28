import Foundation

package struct ReloadNudge {
    package static let window: TimeInterval = 10
    package static let threshold = 3
    package static let message = "Some sites need ads and trackers to load properly."
    package static let action = "Turn Off Ad Blocker"

    package private(set) var host: String?
    package private(set) var isShown = false
    private var reloads: [Date] = []
    private var hasInteracted = false

    package init() {}

    package static func title(for name: String) -> String { "“\(name)” not working correctly?" }

    package static func watches(_ host: String) -> Bool {
        let name = host.hasSuffix(".") ? String(host.dropLast()) : host
        if name == "localhost" || name.hasSuffix(".localhost") || name.contains(":") { return false }
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        return !(parts.count == 4 && parts.allSatisfy { UInt8($0) != nil })
    }

    package mutating func reloaded(on host: String, at now: Date) {
        if self.host != host {
            self.host = host
            reloads = []
            hasInteracted = false
            isShown = false
        }
        reloads.append(now)
        reloads.removeAll { $0 < now.addingTimeInterval(-Self.window) }
        if !hasInteracted, !isShown, reloads.count >= Self.threshold { isShown = true }
    }

    package mutating func dismissed() { isShown = false }

    package mutating func answered() {
        isShown = false
        hasInteracted = true
    }
}
