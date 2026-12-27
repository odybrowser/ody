import Foundation
import OdyDomain
import OdyIdentity

package enum RestoreOperation {
    package static func restore(
        _ backup: StoredBackup, layout: StorageLayout, replacing current: UUID?,
        keepingCurrent: () throws -> StoredBackup?
    ) throws -> GenerationManifest {
        let store = BackupStore(layout: layout)
        try store.verify(backup)
        let staging = try GenerationStaging(layout: layout, origin: .restore, parent: current, backup: backup.id)
        var committed: GenerationFiles?
        do {
            for file in backup.manifest.files {
                try FileManager.default.copyItem(
                    at: backup.url.appendingPathComponent(file.name),
                    to: staging.files.directory.appendingPathComponent(file.name))
            }
            var restored: Set<ProfileID> = []
            for file in backup.manifest.files where file.kind == .context {
                guard let profile = file.profile.map(ProfileID.init) else { continue }
                let database = try ContextDatabase.open(at: staging.files.context(profile), expecting: profile)
                try database.clearSessions()
                try database.close()
                restored.insert(profile)
            }
            let opened = try OpenedGeneration.open(staging.files, readonly: true)
            let held = Set(opened.quarantined.map(\.profile))
            let loaded = Set(opened.contexts.map(\.records.context.profile))
            opened.close()
            guard held.isDisjoint(with: restored), restored.isSubset(of: loaded) else {
                throw StorageFault.invalid("restored contexts")
            }
            _ = try keepingCurrent()
            let files = try staging.commit()
            committed = files
            try StorageSelection(generation: staging.id).write(to: layout)
            committed = nil
            return try GenerationManifest.read(files)
        } catch {
            staging.discard()
            if let committed { try? FileManager.default.removeItem(at: committed.directory) }
            throw error
        }
    }
}
