import Foundation
import OdyDomain

package final class GenerationStaging {
    package let manifest: GenerationManifest
    package let files: GenerationFiles
    private let layout: StorageLayout
    private var isSettled = false

    package init(
        layout: StorageLayout, origin: GenerationManifest.Origin, parent: UUID? = nil, backup: String? = nil
    ) throws {
        self.layout = layout
        manifest = GenerationManifest(id: UUID(), origin: origin, parent: parent, backup: backup)
        files = layout.staged(manifest.id)
        try StorageFiles.makeDirectory(files.contexts)
        try StorageFiles.write(manifest, to: files.manifest)
    }

    package var id: UUID { manifest.id }

    package func commit() throws -> GenerationFiles {
        try FaultProbe.shared.check("generation")
        let destination = layout.generation(manifest.id)
        try StorageFiles.makeDirectory(layout.generations)
        try FileManager.default.moveItem(at: files.directory, to: destination.directory)
        isSettled = true
        return destination
    }

    package func discard() {
        guard !isSettled else { return }
        isSettled = true
        try? FileManager.default.removeItem(at: files.directory)
    }
}
