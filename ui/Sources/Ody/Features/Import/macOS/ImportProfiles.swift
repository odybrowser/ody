import Foundation
import ODK
import OdyApplication

@MainActor
final class ImportProfiles {
    private let file: URL
    private let otherFile: URL
    private let engine: any BrowserApplication
    private let defaultProfile: UUID
    private(set) var pending: Set<UUID> = []

    init(file: URL, otherFile: URL, engine: any BrowserApplication, defaultProfile: UUID) {
        self.file = file
        self.otherFile = otherFile
        self.engine = engine
        self.defaultProfile = defaultProfile
    }

    private func read(_ url: URL) -> Set<UUID> {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            return try JSONDecoder().decode(Set<UUID>.self, from: Data(contentsOf: url))
        } catch {
            NSLog("Ody could not read %@: %@", url.lastPathComponent, "\(error)")
            return []
        }
    }

    func recover(adopted: Set<UUID>?) {
        pending = read(file)
        guard let adopted else { return }
        do {
            try rollback(adopted: adopted)
        } catch {
            NSLog("Ody could not recover an interrupted profile import: %@", "\(error)")
        }
    }

    func reserve(_ ids: [UUID]) throws {
        guard pending.isEmpty else { throw ImportError.cleanup }
        guard !ids.isEmpty else { return }
        guard Set(ids).isDisjoint(with: engine.allProfiles()) else { throw ImportError.destination }
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700])
            try JSONEncoder().encode(ids).write(to: file, options: .atomic)
            pending = Set(ids)
        } catch {
            throw ImportError.save
        }
    }

    func rollback(adopted: Set<UUID>) throws {
        guard !pending.isEmpty else { return }
        let abandoned = ImportRecovery.abandonedProfiles(
            pending: pending, adopted: adopted, listed: Set(engine.allProfiles()), default: defaultProfile)
        var failed = false
        for id in abandoned where !engine.deleteBrowserContext(id: id) { failed = true }
        guard !failed else { throw ImportError.cleanup }
        try clear()
    }

    func prepareForRestore(adopted: Set<UUID>?) throws {
        if ImportRecovery.clearsBeforeRestore(pending: pending, adopted: adopted) { try clear() }
        if ImportRecovery.clearsBeforeRestore(pending: read(otherFile), adopted: adopted) {
            try FileManager.default.removeItem(at: otherFile)
        }
    }

    func clear() throws {
        guard !pending.isEmpty else { return }
        try FileManager.default.removeItem(at: file)
        pending = []
    }
}
