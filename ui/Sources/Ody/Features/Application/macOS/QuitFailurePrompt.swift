import AppKit
import OdyApplication

@MainActor
final class QuitFailurePrompt {
    #if DEBUG
        var scripted: [QuitRecovery] = []
        var scriptedDelay: Duration = .zero
        var beforeScripted: () -> Void = {}
    #endif

    func resolve(_ failure: QuitFailure) async -> QuitRecovery {
        #if DEBUG
            if !scripted.isEmpty {
                if scriptedDelay > .zero { try? await Task.sleep(for: scriptedDelay) }
                beforeScripted()
                return scripted.removeFirst()
            }
        #endif
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "\(name) couldn’t save your tabs and windows"
        alert.informativeText = "Your latest changes aren’t on disk yet. Try again, or keep browsing and quit later."
        alert.addButton(withTitle: "Try Again")
        alert.addButton(withTitle: "Keep Browsing").keyEquivalent = "\u{1b}"
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow else {
            return alert.runModal() == .alertFirstButtonReturn ? .retry : .stay
        }
        return await alert.beginSheetModal(for: window) == .alertFirstButtonReturn ? .retry : .stay
    }
}
