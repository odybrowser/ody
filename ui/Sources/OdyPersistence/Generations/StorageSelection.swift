import Foundation

package struct StorageSelection: Codable, Equatable, Sendable {
    package static let version = 1

    package var version = StorageSelection.version
    package let generation: UUID
    package let selectedAt: Date

    package init(generation: UUID, selectedAt: Date = .now) {
        self.generation = generation
        self.selectedAt = selectedAt
    }

    package static func read(_ layout: StorageLayout) throws -> StorageSelection? {
        guard FileManager.default.fileExists(atPath: layout.selection.path) else { return nil }
        return try StorageFiles.read(StorageSelection.self, from: layout.selection, version: version)
    }

    package func write(to layout: StorageLayout) throws {
        try FaultProbe.shared.check("selection")
        try StorageFiles.write(self, to: layout.selection)
    }
}

package struct GenerationManifest: Codable, Equatable, Sendable {
    package enum Origin: String, Codable, Sendable {
        case legacyImport
        case restore
        case firstLaunch
    }

    package static let version = 1

    package var version = GenerationManifest.version
    package let id: UUID
    package let createdAt: Date
    package let origin: Origin
    package let parent: UUID?
    package let backup: String?

    package init(id: UUID, createdAt: Date = .now, origin: Origin, parent: UUID? = nil, backup: String? = nil) {
        self.id = id
        self.createdAt = createdAt
        self.origin = origin
        self.parent = parent
        self.backup = backup
    }

    package static func read(_ files: GenerationFiles) throws -> GenerationManifest {
        try StorageFiles.read(GenerationManifest.self, from: files.manifest, version: version)
    }
}
