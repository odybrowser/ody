import Foundation

package enum FeedItemLimit: Int, CaseIterable, Sendable {
    case five = 5
    case ten = 10
    case twentyFive = 25
    case fifty = 50

    package static let standard = ten

    package var title: String { "\(rawValue) items" }
}

package enum FeedAge: Int, CaseIterable, Sendable {
    case allTime = 0
    case hour = 1
    case sixHours = 6
    case twelveHours = 12
    case day = 24
    case threeDays = 72

    package var title: String {
        switch self {
        case .allTime: "All Time"
        case .hour: "1 hour"
        case .threeDays: "3 days"
        case .sixHours, .twelveHours, .day: "\(rawValue) hours"
        }
    }

    package func includes(_ date: Date?, at now: Date) -> Bool {
        guard self != .allTime else { return true }
        guard let date else { return false }
        return now.timeIntervalSince(date) <= TimeInterval(rawValue * 3600)
    }
}

package enum FeedAddress {
    package static func typed(_ text: String) -> URL? {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.lowercased().hasPrefix("feed://") { text = "https://" + text.dropFirst(7) }
        if text.lowercased().hasPrefix("feed:") { text = String(text.dropFirst(5)) }
        if !text.contains("://") { text = "https://" + text }
        return link(text, relativeTo: nil)
    }

    package static func link(_ text: String, relativeTo base: URL?) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 2048,
            text.unicodeScalars.allSatisfy({ !CharacterSet.whitespacesAndNewlines.contains($0) }),
            let url = URL(string: text, relativeTo: base)?.absoluteURL,
            let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
            let host = url.host(), !host.isEmpty, url.user == nil, url.password == nil
        else { return nil }
        return url
    }

    package static func read(_ address: URL) -> URL {
        guard address.scheme?.lowercased() == "http",
            var parts = URLComponents(url: address, resolvingAgainstBaseURL: true)
        else { return address }
        parts.scheme = "https"
        if parts.port == 80 { parts.port = nil }
        return parts.url ?? address
    }

    package static func title(of address: URL) -> String {
        let host = (address.host() ?? address.absoluteString).lowercased()
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
