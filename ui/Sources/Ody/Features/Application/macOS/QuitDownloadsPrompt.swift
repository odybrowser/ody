import AppKit

@MainActor
final class QuitDownloadsPrompt {
    #if DEBUG
        var scripted: [Bool] = []
    #endif

    func confirms() async -> Bool {
        #if DEBUG
            if !scripted.isEmpty { return scripted.removeFirst() }
        #endif
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.messageText = "Downloads in progress"
        alert.informativeText = "There are downloads in progress. Closing the application will cancel them."
        alert.addButton(withTitle: "Close \(name)")
        alert.addButton(withTitle: "Keep browsing").keyEquivalent = "\u{1b}"
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow else {
            return alert.runModal() == .alertFirstButtonReturn
        }
        return await alert.beginSheetModal(for: window) == .alertFirstButtonReturn
    }
}
