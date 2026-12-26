import Foundation

@MainActor
final class SessionRestorationClient {
    struct Key: Codable, Hashable {
        struct Browser: Codable, Hashable {
            let windowID: UUID
            let contextID: UUID
        }

        let itemId: UUID
        let browser: Browser
    }

    let lastSession: [Key: Int32]
    private let url: URL
    private var written: [Key: Int32]
    private var frozen = false

    init(directory: URL) {
        url = directory.appendingPathComponent("StorableSessionRestorationData.json")
        lastSession = (try? Data(contentsOf: url)).flatMap { Self.mapping(from: $0) } ?? [:]
        written = lastSession
    }

    nonisolated static func mapping(from data: Data) -> [Key: Int32]? {
        (try? JSONDecoder().decode(Stored.self, from: data))?.mapping.values
    }

    func owner(ofTab sessionID: Int32, contextID: UUID, windowID: UUID) -> Key? {
        let owners = lastSession.filter { $0.value == sessionID && $0.key.browser.contextID == contextID }.keys
        return owners.first { $0.browser.windowID == windowID } ?? owners.first
    }

    @discardableResult
    func save(_ mapping: [Key: Int32]) -> Bool {
        guard !frozen, mapping != written else { return true }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(Stored(mapping: Mapping(values: mapping))).write(to: url, options: .atomic)
            written = mapping
            return true
        } catch {
            NSLog("Ody: couldn't save %@: %@", url.lastPathComponent, "\(error)")
            return false
        }
    }

    func freeze() {
        frozen = true
    }

    private struct Stored: Codable {
        var version = 1
        let mapping: Mapping
    }

    private struct Mapping: Codable {
        let values: [Key: Int32]

        init(values: [Key: Int32]) { self.values = values }

        private enum CodingKeys: String, CodingKey { case keysToValues }

        init(from decoder: Decoder) throws {
            var list = try decoder.container(keyedBy: CodingKeys.self).nestedUnkeyedContainer(forKey: .keysToValues)
            var values: [Key: Int32] = [:]
            while !list.isAtEnd {
                let key = try list.decode(Key.self)
                values[key] = try list.decode(Int32.self)
            }
            self.values = values
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            var list = container.nestedUnkeyedContainer(forKey: .keysToValues)
            for (key, value) in values.sorted(by: { $0.key.itemId.uuidString < $1.key.itemId.uuidString }) {
                try list.encode(key)
                try list.encode(value)
            }
        }
    }
}
