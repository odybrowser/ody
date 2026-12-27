import AppKit
import OdyApplication

@MainActor
final class StorageNoticePrompt {
    var retry: () -> Void = {}
    private weak var sheet: NSWindow?

    func present(_ notice: StorageHealth.Notice) -> Bool {
        dismiss()
        let application = NSApplication.shared
        guard
            let window = application.keyWindow ?? application.mainWindow
                ?? application.orderedWindows.first(where: { $0.isVisible && $0.canBecomeMain })
        else { return false }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.alertStyle = .warning
        switch notice {
        case .unsaved:
            alert.messageText = "\(name) can’t save your tabs and windows"
            alert.informativeText =
                "Your latest changes aren’t on disk yet. \(name) keeps trying. Check that your disk has free space."
        case .refusing:
            alert.messageText = "That change wasn’t made"
            alert.informativeText =
                "\(name) couldn’t save your tabs and windows. Check that your disk has free space, then try again."
        }
        alert.addButton(withTitle: "Try Again")
        alert.addButton(withTitle: "Keep Browsing").keyEquivalent = "\u{1b}"
        sheet = alert.window
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.sheet = nil
            if response == .alertFirstButtonReturn { self?.retry() }
        }
        return true
    }

    func dismiss() {
        guard let sheet, let parent = sheet.sheetParent else { return }
        self.sheet = nil
        parent.endSheet(sheet, returnCode: .cancel)
    }

    func repeated() { NSSound.beep() }
}
