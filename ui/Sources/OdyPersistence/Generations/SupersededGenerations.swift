import Foundation

package struct SupersededGenerations: Sendable {
    package enum Kept: String, Error, Sendable {
        case selected
        case parent
        case unknownFolder
        case extraFiles
        case unreadable
        case quarantined
        case noEqualBackup
        case notPinned
    }

    package struct Report: Equatable, Sendable {
        package var blocked: String?
        package var removed: [UUID] = []
        package var returned: [UUID] = []
        package var setAside: [UUID: String] = [:]
        package var kept: [String: Kept] = [:]

        package var changed: Bool { !removed.isEmpty || !returned.isEmpty || !setAside.isEmpty }
    }

    private static let aside = ".superseded-"

    package let layout: StorageLayout
    private let backups: BackupStore

    package init(layout: StorageLayout) {
        self.layout = layout
        backups = BackupStore(layout: layout)
    }

    package static func hasWork(in layout: StorageLayout) -> Bool {
        let stored = (try? FileManager.default.contentsOfDirectory(atPath: layout.generations.path)) ?? []
        return stored.count(where: { !$0.hasPrefix(".") }) > 1 || stored.contains { $0.hasPrefix(aside) }
    }

    package func settle() -> Report {
        var report = Report()
        guard let selected = try? StorageSelection.read(layout)?.generation else {
            report.blocked = "selection"
            return report
        }
        guard let manifest = try? GenerationManifest.read(layout.generation(selected)), manifest.id == selected else {
            report.blocked = "selectedManifest"
            return report
        }
        if let pending = pendingWork() {
            report.blocked = pending
            return report
        }
        finishSetAside(&report)
        for name in layout.storedGenerations() {
            guard let id = UUID(uuidString: name), id.uuidString == name else {
                report.kept[name] = .unknownFolder
                continue
            }
            if id == selected {
                report.kept[name] = .selected
            } else if id == manifest.parent {
                report.kept[name] = .parent
            } else {
                switch proof(of: id) {
                case .failure(let kept): report.kept[name] = kept
                case .success(let proof):
                    if setAside(id, proof) {
                        report.setAside[id] = proof.backup.id
                    } else {
                        report.kept[name] = .notPinned
                    }
                }
            }
        }
        return report
    }

    private func pendingWork() -> String? {
        let files = FileManager.default
        if files.fileExists(atPath: layout.pendingImport.path) { return "import" }
        if !((try? files.contentsOfDirectory(atPath: layout.staging.path)) ?? []).isEmpty { return "staging" }
        let root = (try? files.contentsOfDirectory(atPath: layout.root.path)) ?? []
        return root.contains { $0.hasPrefix("selection.unreadable-") } ? "refusedLaunch" : nil
    }

    private func finishSetAside(_ report: inout Report) {
        let stored = (try? FileManager.default.contentsOfDirectory(atPath: layout.generations.path)) ?? []
        for name in stored.sorted() where name.hasPrefix(Self.aside) {
            guard let id = UUID(uuidString: String(name.dropFirst(Self.aside.count))) else { continue }
            let folder = layout.generations.appendingPathComponent(name, isDirectory: true)
            if pinnedBackup(of: id) != nil {
                if (try? FileManager.default.removeItem(at: folder)) != nil { report.removed.append(id) }
            } else if (try? FileManager.default.moveItem(at: folder, to: layout.generation(id).directory)) != nil {
                report.returned.append(id)
            }
        }
    }

    private func pinnedBackup(of id: UUID) -> StoredBackup? {
        backups.list().first { backup in
            guard backup.manifest.generation == id, let pin = BackupPin.read(in: backup.url), pin.generation == id,
                !pin.contents.isEmpty, (try? backups.verify(backup)) != nil
            else { return false }
            return (try? digests(of: Set(pin.contents.keys), in: backup.url)) == pin.contents
        }
    }

    private struct Proof {
        let backup: StoredBackup
        let contents: [String: String]
    }

    private func proof(of id: UUID) -> Result<Proof, Kept> {
        let files = layout.generation(id)
        guard let names = contents(of: files) else { return .failure(.extraFiles) }
        guard let manifest = try? GenerationManifest.read(files), manifest.id == id,
            let opened = try? OpenedGeneration.open(files, readonly: true)
        else { return .failure(.unreadable) }
        let quarantined = !opened.quarantined.isEmpty
        opened.close()
        guard !quarantined else { return .failure(.quarantined) }
        guard contents(of: files) == names, let digests = try? digests(of: names, in: files.directory) else {
            return .failure(.unreadable)
        }
        let equal = backups.list().first { backup in
            guard backup.manifest.generation == id,
                backup.manifest.files.allSatisfy({ $0.kind != .quarantined }),
                Set(backup.manifest.files.map(\.name)) == names, (try? backups.verify(backup)) != nil
            else { return false }
            return (try? self.digests(of: names, in: backup.url)) == digests
        }
        return equal.map { .success(Proof(backup: $0, contents: digests)) } ?? .failure(.noEqualBackup)
    }

    private func contents(of files: GenerationFiles) -> Set<String>? {
        let manager = FileManager.default
        guard let top = try? manager.contentsOfDirectory(atPath: files.directory.path),
            Set(top) == ["manifest.json", "application.sqlite", "contexts"],
            let contexts = try? manager.contentsOfDirectory(atPath: files.contexts.path),
            contexts.allSatisfy({ name in
                UUID(uuidString: String(name.dropLast(7))).map { "\($0.uuidString).sqlite" } == name
            })
        else { return nil }
        return Set(["application.sqlite"] + contexts.map { "contexts/\($0)" })
    }

    private func digests(of names: Set<String>, in folder: URL) throws -> [String: String] {
        var digests: [String: String] = [:]
        for name in names { digests[name] = try ContentDigest.of(folder.appendingPathComponent(name)) }
        return digests
    }

    private func setAside(_ id: UUID, _ proof: Proof) -> Bool {
        do {
            let pin = BackupPin.read(in: proof.backup.url)
            if pin?.generation != id || pin?.contents != proof.contents {
                try BackupPin(generation: id, contents: proof.contents).write(in: proof.backup.url)
            }
            guard pinnedBackup(of: id)?.id == proof.backup.id else { return false }
            try FileManager.default.moveItem(
                at: layout.generation(id).directory,
                to: layout.generations.appendingPathComponent(Self.aside + id.uuidString, isDirectory: true))
            return true
        } catch {
            return false
        }
    }
}
