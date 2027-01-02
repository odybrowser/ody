import AppKit
import OdyCapture

extension CaptureController {
    func keepEditableCopy(of result: CapturedRegion, from source: URL?) {
        ask(.keep) { [weak self] in
            guard let self else { return }
            do {
                if !result.isSaved(in: library) { try result.store(result.image, in: library, from: source) }
                try result.keepEditable(in: library)
            } catch { host?.window?.presentError(error) }
        }
    }

    func removeEditableCopy(of file: URL) {
        ask(.remove) { [weak self] in
            guard let self else { return }
            do { try library.removeProject(of: file) } catch { host?.window?.presentError(error) }
        }
    }

    func editOriginal(of file: URL) {
        cancel()
        Task { @MainActor [weak self] in self?.openOriginal(of: file) }
    }

    private func openOriginal(of file: URL) {
        guard let host, let window = host.window else { return }
        let result: CapturedRegion
        do {
            let project = try library.project(of: file)
            guard let image = (try? Data(contentsOf: file)).flatMap({ NSBitmapImageRep(data: $0)?.cgImage }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            result = CapturedRegion(project: project, image: image, file: file)
        } catch CaptureProject.Failure.missing {
            return ask(.missing)
        } catch CaptureProject.Failure.unreadable {
            return ask(.unreadable)
        } catch {
            window.presentError(error)
            return
        }
        let library = library
        let dismiss: () -> Void = { [weak self] in self?.projectEditor.close() }
        projectEditor.show(over: window, onClose: dismiss) {
            CaptureEditor(
                result: result, memory: tools, palette: host.theme.primaryColorPalette, library: library,
                cancel: dismiss,
                copy: { [weak self] image in (try? result.png(image)).flatMap { self?.write($0) } ?? false },
                save: { edit in
                    do {
                        try result.save(edit, in: library, from: nil)
                        return true
                    } catch {
                        window.presentError(error)
                        return false
                    }
                }
            ) { edit in
                do {
                    try result.apply(edit, in: library)
                    dismiss()
                } catch { window.presentError(error) }
            }
        }
    }

    private func ask(_ prompt: CaptureProjectPrompt, then work: @escaping () -> Void = {}) {
        guard let window = host?.window else { return }
        let alert = NSAlert()
        alert.messageText = prompt.title
        alert.informativeText = prompt.text
        if let action = prompt.action {
            alert.addButton(withTitle: action)
            alert.addButton(withTitle: "Cancel")
            alert.buttons[0].hasDestructiveAction = prompt == .remove
        }
        alert.beginSheetModal(for: window) { response in
            if prompt.action != nil, response == .alertFirstButtonReturn { work() }
        }
    }
}
