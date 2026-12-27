import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity

package struct BackupContents: Sendable {
    package var summary = BackupSummary()
    package var directory: [SpaceReference] = []
    package var contexts: [ContextRecords] = []
}

extension BackupStore {
    @discardableResult
    package func verify(_ backup: StoredBackup) throws -> BackupSummary { try read(backup).summary }

    package func read(_ backup: StoredBackup) throws -> BackupContents {
        var contents = BackupContents()
        var held: Set<ProfileID> = []
        var references: [SpaceReference] = []
        guard backup.manifest.files.count(where: { $0.kind == .application }) == 1 else {
            throw StorageFault.missing("application.sqlite")
        }
        for file in backup.manifest.files {
            let url = backup.url.appendingPathComponent(file.name)
            guard FileManager.default.fileExists(atPath: url.path) else { throw StorageFault.missing(file.name) }
            let measured = try FileDigest.sha256(of: url)
            guard measured.bytes == file.bytes, measured.digest == file.digest else {
                throw StorageFault.digest(file.name)
            }
            switch file.kind {
            case .application:
                let database = try ApplicationDatabase.open(at: url, readonly: true)
                defer { try? database.close() }
                let loaded = try database.load()
                guard loaded.revision == file.revision else { throw StorageFault.invalid("revision \(file.name)") }
                references = loaded.records.directory
                contents.summary.windows = loaded.records.windows.count
            case .context:
                guard let profile = file.profile.map(ProfileID.init) else {
                    throw StorageFault.invalid("profile \(file.name)")
                }
                let database = try ContextDatabase.open(at: url, expecting: profile, readonly: true)
                defer { try? database.close() }
                let loaded = try database.load()
                guard loaded.revision == file.revision else { throw StorageFault.invalid("revision \(file.name)") }
                contents.contexts.append(loaded.records)
                contents.summary.contexts += 1
                contents.summary.tabs += loaded.records.tabs.count
                contents.summary.archive += loaded.records.archive.count
            case .quarantined:
                if let profile = file.profile.map(ProfileID.init), held.insert(profile).inserted {
                    contents.summary.quarantined += 1
                }
            }
        }
        for reference in references where !held.contains(reference.context.profile) {
            let records = contents.contexts.first { $0.context == reference.context }
            guard records?.spaces[reference.space]?.isShared == true else {
                throw StorageFault.invalid("reference \(reference.space)")
            }
            contents.summary.spaces += 1
            contents.directory.append(reference)
        }
        return contents
    }
}
