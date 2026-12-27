import AppKit
import Foundation
import OdyApplication

@MainActor
final class FaviconCache {
    private let files: FaviconFiles
    private var images: [UUID: NSImage?] = [:]

    init(directory: URL) {
        files = FaviconFiles(directory: directory)
    }

    func image(for id: UUID) -> NSImage? {
        if let image = images[id] { return image }
        let image = files.bytes(for: id).flatMap { NSImage(data: $0) }
        images[id] = .some(image)
        return image
    }

    func set(_ image: NSImage, for id: UUID) {
        guard let png = image.pngData, files.write(png, for: id) else { return }
        images[id] = .some(image)
    }

    func remove(for id: UUID) -> Bool {
        guard files.remove(for: id) else { return false }
        images[id] = .some(nil)
        return true
    }

    func prune(keeping ids: Set<UUID>) {
        for id in files.prune(keeping: ids) { images[id] = nil }
    }
}

extension NSImage {
    fileprivate var pngData: Data? {
        tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:])
    }
}
