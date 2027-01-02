import AppKit
import OdyCapture

struct CaptureProjectFolder {
    struct Contents {
        let document: CaptureDocument
        let unit: CGFloat
        let original: CGImage
        let assets: [UUID: CGImage]
    }

    static let suffix = "editable"

    let directory: URL

    init(beside capture: URL) { directory = capture.appendingPathExtension(Self.suffix) }

    var exists: Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }

    private var project: URL { directory.appendingPathComponent("project.json") }

    private static func image(_ name: String, in directory: URL) -> URL {
        directory.appendingPathComponent(name).appendingPathExtension("png")
    }

    func write(_ contents: Contents) throws {
        let staged = try stage(contents)
        do { try adopt(staged) } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
    }

    func adopt(_ staged: URL) throws {
        if exists {
            _ = try FileManager.default.replaceItemAt(directory, withItemAt: staged)
        } else {
            try FileManager.default.moveItem(at: staged, to: directory)
        }
    }

    func stage(_ contents: Contents) throws -> URL {
        let files = FileManager.default
        let stored = CaptureProject(contents.document, unit: contents.unit)
        _ = try stored.document()
        let staged = directory.deletingLastPathComponent().appendingPathComponent(
            ".\(UUID().uuidString).\(Self.suffix)", isDirectory: true)
        try files.createDirectory(at: staged, withIntermediateDirectories: true)
        do {
            try JSONEncoder().encode(stored).write(to: staged.appendingPathComponent(project.lastPathComponent))
            try contents.original.pngData().write(to: Self.image("original", in: staged))
            for id in Set(contents.document.marks.compactMap(\.asset)) {
                guard let asset = contents.assets[id] else { throw CocoaError(.fileWriteUnknown) }
                try asset.pngData().write(to: Self.image(id.uuidString, in: staged))
            }
        } catch {
            try? files.removeItem(at: staged)
            throw error
        }
        return staged
    }

    func read() throws -> Contents {
        guard exists else { throw CaptureProject.Failure.missing }
        func load(_ name: String) -> CGImage? {
            (try? Data(contentsOf: Self.image(name, in: directory))).flatMap { NSBitmapImageRep(data: $0)?.cgImage }
        }
        guard let data = try? Data(contentsOf: project),
            let stored = try? JSONDecoder().decode(CaptureProject.self, from: data),
            let document = try? stored.document(),
            let original = load("original")
        else { throw CaptureProject.Failure.unreadable }
        var assets: [UUID: CGImage] = [:]
        for id in Set(document.marks.compactMap(\.asset)) {
            guard let asset = load(id.uuidString) else { throw CaptureProject.Failure.unreadable }
            assets[id] = asset
        }
        return Contents(document: document, unit: stored.unit, original: original, assets: assets)
    }

    func remove() throws {
        if exists { try FileManager.default.removeItem(at: directory) }
    }
}

extension CGImage {
    func pngData() throws -> Data {
        guard let data = NSBitmapImageRep(cgImage: self).representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }
}
