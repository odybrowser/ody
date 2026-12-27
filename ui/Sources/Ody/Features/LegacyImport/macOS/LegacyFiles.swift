import Foundation

enum LegacyFiles {
    private struct LegacyFileVersion: Decodable {
        let version: Int
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func sidebar(from data: Data) throws -> LegacySidebar {
        try decode(LegacySidebarFile.self, from: data, version: LegacySidebarFile.version).state()
    }

    static func windows(from data: Data) throws -> LegacyWindowsFile {
        try decode(LegacyWindowsFile.self, from: data, version: LegacyWindowsFile.version)
    }

    static func sessions(from data: Data) -> [LegacySessionKey: Int32]? {
        (try? JSONDecoder().decode(LegacySessions.self, from: data))?.values
    }

    private static func decode<Snapshot: Decodable>(
        _ type: Snapshot.Type, from data: Data, version supported: Int
    ) throws -> Snapshot {
        let version = try decoder.decode(LegacyFileVersion.self, from: data).version
        guard version <= supported else { throw LegacyFileError.newerVersion(version) }
        return try decoder.decode(Snapshot.self, from: data)
    }
}

struct LegacySessionKey: Decodable, Hashable {
    struct Browser: Decodable, Hashable {
        let windowID: UUID
        let contextID: UUID
    }

    let itemId: UUID
    let browser: Browser
}

private struct LegacySessions: Decodable {
    let values: [LegacySessionKey: Int32]

    private enum CodingKeys: String, CodingKey { case mapping }
    private enum MappingKeys: String, CodingKey { case keysToValues }

    init(from decoder: Decoder) throws {
        let mapping = try decoder.container(keyedBy: CodingKeys.self)
            .nestedContainer(keyedBy: MappingKeys.self, forKey: .mapping)
        var list = try mapping.nestedUnkeyedContainer(forKey: .keysToValues)
        var values: [LegacySessionKey: Int32] = [:]
        while !list.isAtEnd {
            let key = try list.decode(LegacySessionKey.self)
            values[key] = try list.decode(Int32.self)
        }
        self.values = values
    }
}

struct LegacySidebarCopy: Hashable {
    let url: URL
    let date: Date

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        return formatter
    }()

    init?(url: URL) {
        let name = url.lastPathComponent
        guard name.hasPrefix("sidebar."), name.hasSuffix(".json"),
            let date = Self.formatter.date(from: String(name.dropFirst("sidebar.".count).dropLast(".json".count)))
        else { return nil }
        self.url = url
        self.date = date
    }
}
