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

    init(project: CaptureProjectFolder.Contents, image: CGImage, file: URL) {
        original = project.original
        unit = project.unit
        document = project.document
        assets = project.assets
        self.image = image
        savedFile = file
    }

    func png(_ replacement: CGImage? = nil) throws -> Data { try (replacement ?? image).pngData() }

    func isSaved(in library: CaptureLibrary) -> Bool { savedFile.map(library.holds) ?? false }

    func isEditable(in library: CaptureLibrary) -> Bool { savedFile.map(library.editable.contains) ?? false }

    func keepEditable(in library: CaptureLibrary) throws {
        guard let file = savedFile else { throw CocoaError(.fileNoSuchFile) }
        try library.keep(project(document, assets), for: file)
    }

    private func project(_ document: CaptureDocument, _ assets: [UUID: CGImage]) -> CaptureProjectFolder.Contents {
        CaptureProjectFolder.Contents(document: document, unit: unit, original: original, assets: assets)
    }

    func store(_ image: CGImage, in library: CaptureLibrary, from source: URL?) throws {
        try store(CaptureEdit(document: document, assets: assets, image: image), in: library, from: source)
    }

    private func store(_ edit: CaptureEdit, in library: CaptureLibrary, from source: URL?) throws {
        let data = try png(edit.image)
        if let file = savedFile, library.holds(file) {
            if library.editable.contains(file) { try library.keep(project(edit.document, edit.assets), for: file) }
            try library.update(file, with: data)
        } else {
            savedFile = try library.save(data, from: source)
        }
    }

    func save(_ edit: CaptureEdit, in library: CaptureLibrary, from source: URL?) throws {
        try store(edit, in: library, from: source)
        checkpoint(edit)
    }

    func apply(_ edit: CaptureEdit, in library: CaptureLibrary) throws {
        if isSaved(in: library) { try store(edit, in: library, from: nil) }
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
