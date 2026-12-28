import Foundation

package enum SiteBlockingFollowUp {
    package static let title = "Did that fix the issue?"

    package static func message(for name: String) -> String {
        "If it did, we’ll keep blocking ads & trackers on “\(name)”.\nIf it didn’t, we’ll keep it off."
    }

    package static func matches(_ url: URL?, _ expected: URL) -> Bool {
        guard let url else { return false }
        return normalized(url) == normalized(expected)
    }

    private static func normalized(_ url: URL) -> String {
        var text = url.absoluteString.lowercased()
        if text.hasPrefix("http://") { text = "https://" + text.dropFirst(7) }
        if text.hasPrefix("https://www.") { text = "https://" + text.dropFirst(12) }
        return text
    }
}
