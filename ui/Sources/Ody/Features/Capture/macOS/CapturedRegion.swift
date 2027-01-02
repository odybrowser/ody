import AppKit
import Observation
import OdyCapture

struct CaptureEdit {
    let document: CaptureDocument
    let assets: [UUID: CGImage]
    let image: CGImage
}

@MainActor
final class CaptureToolMemory {
    var defaults = CaptureDefaults()
}

@MainActor
@Observable
final class CapturedRegion {
    let original: CGImage
    let unit: CGFloat
    private(set) var document = CaptureDocument()
    private(set) var assets: [UUID: CGImage] = [:]
    private(set) var image: CGImage
    var savedFile: URL?

    init(image: CGImage, unit: CGFloat = 2) {
        original = image
        self.image = image
        self.unit = unit
    }

    func png(_ replacement: CGImage? = nil) throws -> Data {
        guard let data = NSBitmapImageRep(cgImage: replacement ?? image).representation(using: .png, properties: [:])
        else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }

    func isSaved(in library: CaptureLibrary) -> Bool { savedFile.map(library.holds) ?? false }

    func store(_ image: CGImage, in library: CaptureLibrary, from source: URL?) throws {
        let data = try png(image)
        if let file = savedFile, library.holds(file) {
            try library.update(file, with: data)
        } else {
            savedFile = try library.save(data, from: source)
        }
    }

    func save(_ edit: CaptureEdit, in library: CaptureLibrary, from source: URL?) throws {
        try store(edit.image, in: library, from: source)
        checkpoint(edit)
    }

    func apply(_ edit: CaptureEdit, in library: CaptureLibrary) throws {
        if isSaved(in: library) { try store(edit.image, in: library, from: nil) }
        checkpoint(edit)
    }

    private func checkpoint(_ edit: CaptureEdit) {
        let used = Set(edit.document.marks.compactMap(\.asset))
        document = edit.document
        assets = edit.assets.filter { used.contains($0.key) }
        image = edit.image
    }

    func remove(from library: CaptureLibrary) throws {
        if let file = savedFile { try library.remove(file) }
        savedFile = nil
    }
}
