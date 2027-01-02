import AppKit
import Observation
import OdyApplication
import OdyCapture

@MainActor
@Observable
final class CaptureLibrary {
    let directory: URL
    private(set) var items: [MediaItem]

    private struct Metadata: Codable {
        let date: Date
        let address: String?
        let sourceURL: URL?
    }

    private(set) var revisions: [URL: UUID] = [:]
    private(set) var editable: Set<URL> = []

    private let hiddenFile: URL
    private(set) var hidden: Set<URL>

    func hide(_ file: URL) throws {
        let next = hidden.union([MediaItem.canonicalFile(file)])
        try JSONEncoder().encode(next).write(to: hiddenFile, options: .atomic)
        hidden = next
    }

    init(directory: URL) {
        hiddenFile = directory.appendingPathComponent("hidden-media.json")
        let hiddenFiles = (try? JSONDecoder().decode([URL].self, from: Data(contentsOf: hiddenFile))) ?? []
        hidden = Set(hiddenFiles.map(MediaItem.canonicalFile))
        self.directory = directory.resolvingSymlinksInPath().appendingPathComponent("Captures", isDirectory: true)
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .creationDateKey]
        let files =
            (try? FileManager.default.contentsOfDirectory(
                at: self.directory, includingPropertiesForKeys: Array(keys))) ?? []
        items = files.compactMap { entry -> MediaItem? in
            let file = MediaItem.canonicalFile(entry)
            guard file.pathExtension == "png", let values = try? file.resourceValues(forKeys: keys),
                values.isRegularFile == true
            else { return nil }
            let metadata = (try? Data(contentsOf: file.appendingPathExtension("json"))).flatMap {
                try? JSONDecoder().decode(Metadata.self, from: $0)
            }
            return MediaItem(
                file: file, date: metadata?.date ?? values.creationDate ?? .distantPast, isMovie: false,
                captureTitle: metadata?.address ?? file.lastPathComponent, sourceURL: metadata?.sourceURL)
        }.sorted(by: MediaItem.newestFirst)
        for folder in files where folder.pathExtension == CaptureProjectFolder.suffix {
            let capture = MediaItem.canonicalFile(
                self.directory.appendingPathComponent(folder.deletingPathExtension().lastPathComponent))
            if holds(capture) {
                editable.insert(capture)
            } else if !FileManager.default.fileExists(atPath: capture.path) {
                try? FileManager.default.removeItem(at: folder)
            }
        }
    }

    func save(_ png: Data, from source: URL?) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let date = Date.now
        let stamp = date.ISO8601Format().replacingOccurrences(of: ":", with: "-")
        let file = MediaItem.canonicalFile(
            directory.appendingPathComponent("Capture \(stamp) \(UUID().uuidString).png"))
        var components = source.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: true) }
        components?.user = nil
        components?.password = nil
        let sourceURL = components?.url
        let address = sourceURL.map { ReadableAddress.text($0) }
        let metadataFile = file.appendingPathExtension("json")
        try JSONEncoder().encode(Metadata(date: date, address: address, sourceURL: sourceURL)).write(
            to: metadataFile, options: .atomic)
        do {
            try png.write(to: file, options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: metadataFile)
            throw error
        }
        items.insert(
            MediaItem(
                file: file, date: date, isMovie: false, captureTitle: address ?? file.lastPathComponent,
                sourceURL: sourceURL), at: 0)
        return file
    }

    func holds(_ file: URL) -> Bool { items.contains { $0.file == file } }

    func update(_ file: URL, with png: Data, project: CaptureProjectFolder.Contents) throws {
        let folder = CaptureProjectFolder(beside: file)
        guard editable.contains(file), folder.exists else {
            editable.remove(file)
            try png.write(to: file, options: .atomic)
            revisions[file] = UUID()
            return
        }
        let staged = try folder.stage(project)
        let previous = try? Data(contentsOf: file)
        do {
            try png.write(to: file, options: .atomic)
            do { try folder.adopt(staged) } catch {
                try? previous?.write(to: file, options: .atomic)
                throw error
            }
        } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
        revisions[file] = UUID()
    }

    func keep(_ project: CaptureProjectFolder.Contents, for file: URL) throws {
        guard holds(file) else { throw CocoaError(.fileNoSuchFile) }
        try CaptureProjectFolder(beside: file).write(project)
        editable.insert(file)
    }

    func project(of file: URL) throws -> CaptureProjectFolder.Contents {
        let folder = CaptureProjectFolder(beside: file)
        if !folder.exists { editable.remove(file) }
        return try folder.read()
    }

    func removeProject(of file: URL) throws {
        try CaptureProjectFolder(beside: file).remove()
        editable.remove(file)
    }

    func remove(_ file: URL) throws {
        guard items.contains(where: { $0.file == file }) else { return }
        try removeProject(of: file)
        try FileManager.default.removeItem(at: file)
        revisions[file] = nil
        items.removeAll { $0.file == file }
        try? FileManager.default.removeItem(at: file.appendingPathExtension("json"))
    }
}
