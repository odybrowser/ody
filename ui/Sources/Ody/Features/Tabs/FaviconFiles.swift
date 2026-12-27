import Foundation

@MainActor
package final class FaviconFiles {
    private let directory: URL
    private var written: [UUID: Data?] = [:]

    package init(directory: URL) {
        self.directory = directory.appendingPathComponent("favicons")
    }

    package func bytes(for id: UUID) -> Data? {
        if let data = written[id] { return data }
        let data = try? Data(contentsOf: url(for: id))
        written[id] = .some(data)
        return data
    }

    package func write(_ png: Data, for id: UUID) -> Bool {
        guard png != bytes(for: id) else { return false }
        do {
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try png.write(to: url(for: id), options: .atomic)
            written[id] = .some(png)
            return true
        } catch {
            NSLog("Ody: couldn't save a favicon: %@", "\(error)")
            return false
        }
    }

    package func remove(for id: UUID) -> Bool {
        guard bytes(for: id) != nil else { return false }
        try? FileManager.default.removeItem(at: url(for: id))
        written[id] = .some(nil)
        return true
    }

    package func prune(keeping ids: Set<UUID>) -> [UUID] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        var pruned: [UUID] = []
        for url in urls {
            let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent)
            guard let id, !ids.contains(id) else { continue }
            try? FileManager.default.removeItem(at: url)
            written[id] = nil
            pruned.append(id)
        }
        return pruned
    }

    private func url(for id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString).appendingPathExtension("png")
    }
}
