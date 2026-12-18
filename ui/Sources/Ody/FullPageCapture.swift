import AppKit
import DevKit

/// As Arc's full page capture, as seen there: no overlay or editor and nothing in the Library. A JPEG in the
/// temporary folder under the page's title, the same on the clipboard, and a toast whose Save moves the file to the
/// profile's downloads and shows it in Finder.
extension WindowModel {
    func captureFullPage() {
        guard let page = frontPage else { return }
        let pageID = page.id
        let title = page.title
        // Arc's toast for a capture that takes more than half a second.
        let progress = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { self?.present(.capture("Capture in Progress…"), at: .windowContent(pageID)) }
        }
        page.captureFullPage { [weak self] image in
            progress.cancel()
            guard let self, let image = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
            let bitmap = NSBitmapImageRep(cgImage: image)
            let tagged = window?.colorSpace.flatMap(bitmap.retagging(with:)) ?? bitmap
            guard let jpeg = tagged.representation(using: .jpeg, properties: [:]) else { return }
            let name = String(title.replacing(/[^a-zA-Z0-9\-_ ]/, with: "").prefix(80))
            let file = Self.unusedFile(named: name, in: FileManager.default.temporaryDirectory)
            try? jpeg.write(to: file)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setData(jpeg, forType: NSPasteboard.PasteboardType("public.jpeg"))
            present(.screenshotCopied(file), at: .windowContent(pageID))
        }
    }

    func saveFullPageCapture(_ file: URL) {
        dismissToast()
        let name = file.deletingPathExtension().lastPathComponent
        guard let folder = profileID.flatMap({ engine.browserContext(id: $0).preferences.downloadDirectory }) else {
            return
        }
        let saved = Self.unusedFile(named: name, in: folder)
        guard (try? FileManager.default.moveItem(at: file, to: saved)) != nil else { return }
        NSWorkspace.shared.activateFileViewerSelecting([saved])
    }

    /// Arc's name for a capture whose own is taken: the time and the day after it, as `· 8.59pm · 12-17`, then a
    /// count.
    private static func unusedFile(named name: String, in folder: URL) -> URL {
        let file = { (name: String) in folder.appending(path: name).appendingPathExtension("jpeg") }
        let exists = { (name: String) in FileManager.default.fileExists(atPath: file(name).path) }
        guard exists(name) else { return file(name) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "'·' h.mma '·' MM-dd"
        formatter.amSymbol = "am"
        formatter.pmSymbol = "pm"
        let dated = "\(name) \(formatter.string(from: .now))"
        guard exists(dated) else { return file(dated) }
        return file((1...).lazy.map { "\(dated) (\($0))" }.first { !exists($0) } ?? dated)
    }
}
