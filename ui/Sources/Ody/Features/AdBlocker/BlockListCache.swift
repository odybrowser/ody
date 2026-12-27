import Foundation

actor BlockListCache {
    struct Feed: Sendable {
        let id: String
        let urls: [URL]
    }

    static let feeds = ["EasyList", "EasyPrivacy"].map {
        Feed(id: $0, urls: [URL(string: "https://easylist.to/easylist/\($0.lowercased()).txt")!])
    }

    private struct Content: Codable {
        var url: URL
        var text: String
        var lastUpdated: Date?
        var etag: String?
    }

    private struct Archive: Codable {
        var version = 1
        var lists: [String: [Content]] = [:]
    }

    private let file: URL
    private var archive: Archive?

    init(directory: URL) { file = directory.appendingPathComponent("BlockList.json") }

    func contents(for selected: Set<String>) -> [String] {
        load()
        return Self.feeds.filter { selected.contains($0.id) }.map { feed in
            let contents = archive?.lists[feed.id] ?? []
            return contents.isEmpty ? "[Adblock Plus 2.0]" : contents.map(\.text).joined(separator: "\n")
        }
    }

    func isMissing(_ selected: Set<String>) -> Bool {
        load()
        return Self.feeds.contains { selected.contains($0.id) && (archive?.lists[$0.id] ?? []).isEmpty }
    }

    func refresh(_ selected: Set<String>) async -> (changed: Bool, failed: Bool) {
        load()
        var changed = false
        var failed = false
        for feed in Self.feeds where selected.contains(feed.id) {
            let old = archive?.lists[feed.id] ?? []
            var next: [Content] = []
            var replaced = false
            do {
                for url in feed.urls {
                    try Task.checkCancellation()
                    let cached = old.first { $0.url == url }
                    if let date = cached?.lastUpdated, Date().timeIntervalSince(date) < 10800, let cached {
                        next.append(cached)
                        continue
                    }
                    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
                    request.setValue(cached?.etag ?? "", forHTTPHeaderField: "If-None-Match")
                    let (data, response) = try await URLSession.shared.data(for: request)
                    try Task.checkCancellation()
                    guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                    if response.statusCode == 304, let cached {
                        next.append(cached)
                    } else if response.statusCode == 200, let text = String(data: data, encoding: .utf8) {
                        next.append(
                            Content(
                                url: url, text: text, lastUpdated: Date(),
                                etag: response.value(forHTTPHeaderField: "ETag")))
                        replaced = true
                    } else {
                        throw URLError(.badServerResponse)
                    }
                }
                if replaced {
                    archive?.lists[feed.id] = next
                    changed = true
                }
            } catch is CancellationError { break } catch { failed = true }
        }
        if changed, let archive {
            do {
                try FileManager.default.createDirectory(
                    at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try JSONEncoder().encode(archive).write(to: file, options: .atomic)
            } catch { failed = true }
        }
        return (changed, failed)
    }

    private func load() {
        guard archive == nil else { return }
        let saved = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Archive.self, from: $0) }
        archive = saved?.version == 1 ? saved : Archive()
    }
}
