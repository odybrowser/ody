import Foundation
import OdyIdentity

package struct StorageLayout: Sendable {
    package let root: URL

    package init(dataDirectory: URL) {
        root = dataDirectory.appendingPathComponent("Storage", isDirectory: true)
    }

    package var selection: URL { root.appendingPathComponent("selection.json") }
    package var pendingImport: URL { root.appendingPathComponent("import.json") }
    package var generations: URL { root.appendingPathComponent("generations", isDirectory: true) }
    package var staging: URL { root.appendingPathComponent("staging", isDirectory: true) }
    package var backups: URL { root.appendingPathComponent("backups", isDirectory: true) }

    package func generation(_ id: UUID) -> GenerationFiles {
        GenerationFiles(directory: generations.appendingPathComponent(id.uuidString, isDirectory: true))
    }

    package func staged(_ id: UUID) -> GenerationFiles {
        GenerationFiles(directory: staging.appendingPathComponent(id.uuidString, isDirectory: true))
    }

    package func storedGenerations() -> [String] {
        let stored = (try? FileManager.default.contentsOfDirectory(atPath: generations.path)) ?? []
        return stored.filter { !$0.hasPrefix(".") }.sorted()
    }
}

package struct GenerationFiles: Sendable {
    package let directory: URL

    package init(directory: URL) {
        self.directory = directory
    }

    package var manifest: URL { directory.appendingPathComponent("manifest.json") }
    package var application: URL { directory.appendingPathComponent("application.sqlite") }
    package var contexts: URL { directory.appendingPathComponent("contexts", isDirectory: true) }

    package func context(_ profile: ProfileID) -> URL {
        contexts.appendingPathComponent("\(profile.rawValue.uuidString).sqlite")
    }

    package func profiles() -> [ProfileID] {
        let files = (try? FileManager.default.contentsOfDirectory(at: contexts, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "sqlite" }
            .compactMap { UUID(uuidString: $0.deletingPathExtension().lastPathComponent).map(ProfileID.init) }
            .sorted { "\($0)" < "\($1)" }
    }
}

private struct Versioned: Decodable {
    let version: Int
}

enum StorageFiles {
    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    static func makeDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(
            at: url, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    }

    static func write<Value: Encodable>(_ value: Value, to url: URL) throws {
        try makeDirectory(url.deletingLastPathComponent())
        try encoder.encode(value).write(to: url, options: .atomic)
    }

    static func read<Value: Decodable>(_ type: Value.Type, from url: URL, version supported: Int) throws -> Value {
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw StorageFault.unreadable(url.lastPathComponent) }
        guard let version = try? decoder.decode(Versioned.self, from: data).version else {
            throw StorageFault.corrupt(url.lastPathComponent)
        }
        guard version <= supported else { throw StorageFault.newerSchema(version) }
        do { return try decoder.decode(type, from: data) } catch { throw StorageFault.corrupt(url.lastPathComponent) }
    }
}
