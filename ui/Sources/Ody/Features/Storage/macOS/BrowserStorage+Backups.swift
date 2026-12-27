import Foundation
import OdyPersistence

extension BrowserStorage {
    func keepLaunchBackup() {
        guard transfers.unresolved.isEmpty, let current = try? durableRevisions() else { return }
        let latest = backups.list().first { $0.manifest.generation == generation.id }
        guard latest.map({ Self.revisions(in: $0.manifest) != current }) ?? true else { return }
        launch.backup = (try? backups.capture(source, reason: "launch"))?.id
    }

    private func durableRevisions() throws -> [String: UInt64] {
        var revisions = ["application.sqlite": try generation.application.revision()]
        for database in contextDatabases {
            revisions["contexts/\(database.name).sqlite"] = try database.revision()
        }
        return revisions
    }

    private static func revisions(in manifest: BackupManifest) -> [String: UInt64] {
        Dictionary(
            manifest.files.compactMap { file in file.revision.map { (file.name, $0) } }, uniquingKeysWith: { $1 })
    }
}
