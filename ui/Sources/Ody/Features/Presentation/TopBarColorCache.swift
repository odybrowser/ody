import Foundation

package struct TopBarColorCache {
    private struct Entry {
        var color: TopBarColorSample
        var lastUpdated: Date
    }

    private static let defaultsKey = "TopBarColorCache"

    private var entries: [String: Entry] = [:]
    private let defaults: UserDefaults

    package init(defaults: UserDefaults) {
        self.defaults = defaults
        for (key, value) in defaults.dictionary(forKey: Self.defaultsKey) ?? [:] {
            guard let value = value as? [String: Any],
                let hex = (value["Color"] as? String).flatMap({ UInt32($0, radix: 16) }),
                let lastUsed = value["LastUsed"] as? Double
            else { continue }
            let color = TopBarColorSample(
                red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                blue: Double(hex & 0xFF) / 255)
            entries[key] = Entry(color: color, lastUpdated: Date(timeIntervalSinceReferenceDate: lastUsed))
        }
    }

    package func color(for url: URL) -> TopBarColorSample? { entries[Self.key(for: url)]?.color }

    package mutating func store(_ color: TopBarColorSample, for url: URL) {
        entries[Self.key(for: url)] = Entry(color: color, lastUpdated: .now)
    }

    package func save() {
        let newest = entries.sorted { $0.value.lastUpdated > $1.value.lastUpdated }.prefix(50)
        let stored = newest.map { key, entry -> (String, [String: Any]) in
            let channels = [entry.color.red, entry.color.green, entry.color.blue]
            let hex = channels.map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
            return (key, ["Color": hex, "LastUsed": entry.lastUpdated.timeIntervalSinceReferenceDate])
        }
        defaults.set(Dictionary(uniqueKeysWithValues: stored), forKey: Self.defaultsKey)
    }

    package static func key(for url: URL) -> String {
        guard let host = url.host() else { return "NullString" }
        var hash = 5381
        for byte in host.utf8 {
            hash = ((hash & 0x00FF_FFFF_FFFF_FFFF) << 7) &- (hash & 0x00FF_FFFF_FFFF_FFFF) &+ Int(byte)
        }
        return String(hash)
    }
}
