import Foundation
import OdyApplication
import OdyIdentity

package struct BackupSource: Sendable {
    package let id: UUID
    package let files: GenerationFiles
    package let application: ApplicationDatabase
    package let contexts: [ContextDatabase]
    package let quarantined: [ProfileID]

    package init(
        id: UUID, files: GenerationFiles, application: ApplicationDatabase, contexts: [ContextDatabase],
        quarantined: [ProfileID]
    ) {
        self.id = id
        self.files = files
        self.application = application
        self.contexts = contexts
        self.quarantined = quarantined
    }
}

package struct BackupStore: Sendable {
    package let layout: StorageLayout

    package init(layout: StorageLayout) {
        self.layout = layout
    }

    package func list() -> [StoredBackup] {
        let folders =
            (try? FileManager.default.contentsOfDirectory(at: layout.backups, includingPropertiesForKeys: nil)) ?? []
        return folders.filter { !$0.lastPathComponent.hasPrefix(".") }.compactMap { folder in
            let manifest = try? StorageFiles.read(
                BackupManifest.self, from: folder.appendingPathComponent("manifest.json"),
                version: BackupManifest.version)
            return manifest.map { StoredBackup(url: folder, manifest: $0) }
        }
        .sorted { ($0.date, $0.id) > ($1.date, $1.id) }
    }

    package func unreadable() -> [String] {
        let folders =
            (try? FileManager.default.contentsOfDirectory(at: layout.backups, includingPropertiesForKeys: nil)) ?? []
        let readable = Set(list().map(\.id))
        return folders.map(\.lastPathComponent).filter { !$0.hasPrefix(".") && !readable.contains($0) }.sorted()
    }

    package func capture(
        _ generation: BackupSource, reason: String, now: Date = .now,
        retention: BackupRetention? = BackupRetention()
    ) throws -> StoredBackup {
        let id = UUID()
        let staging = layout.backups.appendingPathComponent(".staging-\(id.uuidString)", isDirectory: true)
        try StorageFiles.makeDirectory(staging.appendingPathComponent("contexts", isDirectory: true))
        do {
            var files: [BackupManifest.File] = []
            try generation.application.copy(to: staging.appendingPathComponent("application.sqlite"))
            files.append(
                try file(
                    "application.sqlite", .application, nil, in: staging,
                    revision: try generation.application.revision(), counts: try generation.application.counts()))
            for database in generation.contexts {
                let name = "contexts/\(database.name).sqlite"
                try database.copy(to: staging.appendingPathComponent(name))
                files.append(
                    try file(
                        name, .context, database.context.profile.rawValue, in: staging,
                        revision: try database.revision(), counts: try database.counts()))
            }
            for profile in generation.quarantined {
                for suffix in ["", "-journal"] {
                    let source = URL(fileURLWithPath: generation.files.context(profile).path + suffix)
                    guard FileManager.default.fileExists(atPath: source.path) else { continue }
                    let name = "contexts/\(source.lastPathComponent)"
                    try FileManager.default.copyItem(at: source, to: staging.appendingPathComponent(name))
                    files.append(
                        try file(name, .quarantined, profile.rawValue, in: staging, revision: nil, counts: [:]))
                }
            }
            let manifest = BackupManifest(
                id: id, createdAt: now, generation: generation.id, reason: reason, files: files, assets: [])
            try StorageFiles.write(manifest, to: staging.appendingPathComponent("manifest.json"))
            _ = try verify(StoredBackup(url: staging, manifest: manifest))
            let destination = layout.backups.appendingPathComponent(Self.name(for: now, id: id), isDirectory: true)
            try FileManager.default.moveItem(at: staging, to: destination)
            if let retention { rotate(retention, now: now) }
            return StoredBackup(url: destination, manifest: manifest)
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
    }

    @discardableResult
    package func rotate(_ retention: BackupRetention, now: Date = .now) -> [String] {
        let backups = list()
        let expired = Set(retention.expired(backups.map { (id: $0.id, date: $0.date) }, now: now))
        let removed = backups.filter { expired.contains($0.id) && !BackupPin.isPresent(in: $0.url) }
        for backup in removed { try? FileManager.default.removeItem(at: backup.url) }
        return removed.map(\.id).sorted()
    }

    private func file(
        _ name: String, _ kind: BackupManifest.Kind, _ profile: UUID?, in folder: URL, revision: UInt64?,
        counts: [String: Int]
    ) throws -> BackupManifest.File {
        let measured = try FileDigest.sha256(of: folder.appendingPathComponent(name))
        return BackupManifest.File(
            name: name, kind: kind, profile: profile, bytes: measured.bytes, digest: measured.digest,
            revision: revision, counts: counts)
    }

    private static func name(for date: Date, id: UUID) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        return "\(formatter.string(from: date))-\(id.uuidString.prefix(8))"
    }
}
