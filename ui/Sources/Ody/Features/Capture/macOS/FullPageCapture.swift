import AppKit
import ODK
import OdyCapture

extension CaptureController {
    func captureFullPage(of page: any Page) {
        let pageID = page.id
        let title = page.title
        let progress = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { self?.host?.show(.inProgress, on: pageID) }
        }
        page.captureFullPage { [weak self] image in
            progress.cancel()
            guard let self, let host = self.host else { return }
            guard let image = image?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
                return host.show(.failed, on: pageID)
            }
            let bitmap = NSBitmapImageRep(cgImage: image)
            let tagged = host.window?.colorSpace.flatMap(bitmap.retagging(with:)) ?? bitmap
            guard let jpeg = tagged.representation(using: .jpeg, properties: [:]) else {
                return host.show(.failed, on: pageID)
            }
            let base = CaptureFileName.base(for: title)
            let name =
                host.downloadFolder.map { folder in
                    CaptureFileName.unused(base, at: .now) {
                        FileManager.default.fileExists(
                            atPath: folder.appendingPathComponent($0).appendingPathExtension("jpeg").path)
                    }
                } ?? base
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(name)
                .appendingPathExtension("jpeg")
            let written = (try? jpeg.write(to: file)) != nil
            fullPage = (file, pageID, written ? nil : jpeg)
            pasteboard.clearContents()
            guard pasteboard.setData(jpeg, forType: NSPasteboard.PasteboardType("public.jpeg")) else {
                return host.show(.fullPageCopyFailed(file), on: pageID)
            }
            host.show(.fullPageCopied(file), on: pageID)
        }
    }

    func saveFullPage(_ file: URL) {
        guard let host else { return }
        host.dismissNotice()
        let held = fullPage?.file == file ? fullPage : nil
        do {
            guard let folder = host.downloadFolder else { throw CocoaError(.fileNoSuchFile) }
            let saved = folder.appendingPathComponent(file.lastPathComponent)
            if let jpeg = held?.unwritten {
                try jpeg.write(to: saved, options: .withoutOverwriting)
            } else {
                try FileManager.default.moveItem(at: file, to: saved)
            }
            fullPage = nil
            NSWorkspace.shared.activateFileViewerSelecting([saved])
        } catch {
            if let held { host.show(.saveFailed(file, reason: error.localizedDescription), on: held.page) }
        }
    }
}
