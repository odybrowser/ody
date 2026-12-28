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
            try? jpeg.write(to: file)
            pasteboard.clearContents()
            pasteboard.setData(jpeg, forType: NSPasteboard.PasteboardType("public.jpeg"))
            host.show(.fullPageCopied(file), on: pageID)
        }
    }

    func saveFullPage(_ file: URL) {
        guard let host else { return }
        host.dismissNotice()
        guard let saved = host.downloadFolder?.appendingPathComponent(file.lastPathComponent),
            (try? FileManager.default.moveItem(at: file, to: saved)) != nil
        else { return }
        NSWorkspace.shared.activateFileViewerSelecting([saved])
    }
}
