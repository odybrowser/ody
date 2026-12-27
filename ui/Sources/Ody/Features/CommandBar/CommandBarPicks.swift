import Foundation

@MainActor
package final class CommandBarPicks {
    private struct Store: Codable {
        var picks: [String: [String: CommandBarPick]] = [:]
        var commandUsage: [String: [String: CommandUsage]] = [:]
    }

    private let url: URL
    private var store: Store

    package init(directory: URL) {
        url = directory.appendingPathComponent("command-bar.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: url) {
            if let decoded = try? decoder.decode(Store.self, from: data) {
                store = decoded
            } else if let legacy = try? decoder.decode([String: [String: CommandBarPick]].self, from: data) {
                store = Store(picks: legacy)
            } else {
                store = Store()
            }
        } else {
            store = Store()
        }
    }

    package func pick(for query: String, in profileID: UUID) -> CommandBarPick? {
        store.picks[profileID.uuidString]?[query]
    }

    package func commandUsage(in profileID: UUID) -> [String: CommandUsage] {
        store.commandUsage[profileID.uuidString] ?? [:]
    }

    package func record(_ key: String, for query: String, in profileID: UUID) {
        let now = Date.now
        store.picks[profileID.uuidString, default: [:]][query] = CommandBarPick(key: key, selectedAt: now)
        store.picks = store.picks.mapValues { $0.filter { $1.promotes(at: now) } }
            .filter { !$1.isEmpty }
        save()
    }

    package func recordCommand(_ id: String, in profileID: UUID) {
        var usage = store.commandUsage[profileID.uuidString, default: [:]][id] ?? CommandUsage()
        usage.record(at: .now)
        store.commandUsage[profileID.uuidString, default: [:]][id] = usage
        save()
    }

    package func prune(keeping profileIDs: [UUID]) {
        let kept = Set(profileIDs.map(\.uuidString))
        let hasStale =
            store.picks.keys.contains { !kept.contains($0) }
            || store.commandUsage.keys.contains { !kept.contains($0) }
        guard hasStale else { return }
        store.picks = store.picks.filter { kept.contains($0.key) }
        store.commandUsage = store.commandUsage.filter { kept.contains($0.key) }
        save()
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(store).write(to: url, options: .atomic)
    }
}
