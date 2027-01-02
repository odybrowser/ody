import AppKit
import Observation

@MainActor
@Observable
final class CapturedRegion {
    let original: CGImage
    var annotations: [CaptureAnnotation] = []
    var image: CGImage
    var savedFile: URL?

    init(image: CGImage) { original = image; self.image = image }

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

    func apply(_ annotations: [CaptureAnnotation], _ image: CGImage, in library: CaptureLibrary) throws {
        if isSaved(in: library) { try store(image, in: library, from: nil) }
        self.annotations = annotations
        self.image = image
    }

    func remove(from library: CaptureLibrary) throws {
        if let file = savedFile { try library.remove(file) }
        savedFile = nil
    }
}
