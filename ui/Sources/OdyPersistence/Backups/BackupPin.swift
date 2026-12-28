import Foundation

package struct BackupPin: Codable, Equatable, Sendable {
    package static let version = 1
    package static let name = "pin.json"

    package var version = BackupPin.version
    package let generation: UUID
    package let contents: [String: String]
    package let pinnedAt: Date

    package init(generation: UUID, contents: [String: String], pinnedAt: Date = .now) {
        self.generation = generation
        self.contents = contents
        self.pinnedAt = pinnedAt
    }

    package static func isPresent(in backup: URL) -> Bool {
        FileManager.default.fileExists(atPath: backup.appendingPathComponent(name).path)
    }

    package static func read(in backup: URL) -> BackupPin? {
        try? StorageFiles.read(BackupPin.self, from: backup.appendingPathComponent(name), version: version)
    }

    package func write(in backup: URL) throws {
        try DurableFile.write(try StorageFiles.encoder.encode(self), to: backup.appendingPathComponent(Self.name))
    }
}

enum DurableFile {
    static func write(_ data: Data, to url: URL) throws {
        let folder = url.deletingLastPathComponent()
        let staged = folder.appendingPathComponent(".\(url.lastPathComponent)-\(UUID().uuidString)")
        guard FileManager.default.createFile(atPath: staged.path, contents: nil, attributes: [.posixPermissions: 0o600])
        else { throw StorageFault.unreadable(url.lastPathComponent) }
        do {
            let handle = try FileHandle(forWritingTo: staged)
            defer { try? handle.close() }
            try handle.write(contentsOf: data)
            try sync(handle.fileDescriptor, url)
            guard rename(staged.path, url.path) == 0 else { throw StorageFault.unreadable(url.lastPathComponent) }
            let directory = open(folder.path, O_RDONLY)
            guard directory >= 0 else { throw StorageFault.unreadable(folder.lastPathComponent) }
            defer { close(directory) }
            try sync(directory, folder)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
    }

    private static func sync(_ descriptor: Int32, _ url: URL) throws {
        guard fcntl(descriptor, F_FULLFSYNC) == 0 || fsync(descriptor) == 0 else {
            throw StorageFault.unreadable(url.lastPathComponent)
        }
    }
}
