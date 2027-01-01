import Foundation

package struct FeedEntry: Hashable, Sendable {
    package let url: URL
    package let title: String
    package let date: Date?

    package init(url: URL, title: String, date: Date?) {
        self.url = url
        self.title = title
        self.date = date
    }
}

package struct Feed: Hashable, Sendable {
    package var title: String?
    package var site: URL?
    package var entries: [FeedEntry]

    package init(title: String? = nil, site: URL? = nil, entries: [FeedEntry] = []) {
        self.title = title
        self.site = site
        self.entries = entries
    }

    package func items(limit: FeedItemLimit, age: FeedAge, at now: Date) -> [LiveFolderItem] {
        var links = Set<URL>()
        var items: [LiveFolderItem] = []
        for entry in entries where items.count < limit.rawValue {
            guard age.includes(entry.date, at: now), links.insert(entry.url).inserted else { continue }
            items.append(LiveFolderItem(url: entry.url, title: entry.title))
        }
        return items
    }
}

package enum FeedText {
    package static let titleLimit = 300

    package static func plain(_ text: String) -> String {
        var text = text
        if text.contains("<") { text = text.replacing(/<\/?[A-Za-z][^>]*>/, with: "") }
        if text.contains("&") {
            text = text.replacing(/&(#[0-9]{1,7}|#[xX][0-9A-Fa-f]{1,6}|[A-Za-z]{2,6});/) { match in
                character(named: String(match.output.1)) ?? String(match.output.0)
            }
        }
        let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        return String(words.joined(separator: " ").prefix(titleLimit))
    }

    private static func character(named name: String) -> String? {
        let named = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " "]
        if let known = named[name] { return known }
        guard name.hasPrefix("#") else { return nil }
        let digits = name.dropFirst()
        let value =
            digits.first == "x" || digits.first == "X" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
        guard let value, value >= 32, let scalar = Unicode.Scalar(value) else { return nil }
        return String(scalar)
    }

    package static func date(_ text: String) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 64 else { return nil }
        if let date = try? Date(text, strategy: .iso8601) { return date }
        if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) {
            return date
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        for format in [
            "EEE, d MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm:ss zzz", "d MMM yyyy HH:mm:ss Z",
            "d MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm Z", "EEE, d MMM yyyy HH:mm zzz", "yyyy-MM-dd",
        ] {
            formatter.dateFormat = format
            if let date = formatter.date(from: text) { return date }
        }
        return nil
    }
}
