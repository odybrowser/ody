import Foundation

package struct PendingImport: Codable, Equatable, Sendable {
    package static let version = 1

    package var version = PendingImport.version
    package let generation: UUID

    package init(generation: UUID) {
        self.generation = generation
    }

    package func write(to layout: StorageLayout) throws {
        try StorageFiles.write(self, to: layout.pendingImport)
    }

    package static func clear(_ layout: StorageLayout) {
        try? FileManager.default.removeItem(at: layout.pendingImport)
    }

    package static func settle(_ layout: StorageLayout) {
        guard FileManager.default.fileExists(atPath: layout.pendingImport.path) else { return }
        if let pending = try? StorageFiles.read(PendingImport.self, from: layout.pendingImport, version: version) {
            try? FileManager.default.removeItem(at: layout.generation(pending.generation).directory)
        }
        clear(layout)
    }
}
