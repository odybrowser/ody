import AppKit
import OdyApplication

@MainActor
struct DownloadFileActions: DownloadFiles {
    func open(_ file: URL) {
        NSWorkspace.shared.open(file)
    }

    func reveal(_ file: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([file])
    }

    func copy(_ file: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([file as NSURL])
    }

    func share(_ file: URL, with service: DownloadShareService) {
        let name: NSSharingService.Name =
            switch service {
            case .message: .composeMessage
            case .airDrop: .sendViaAirDrop
            }
        NSSharingService(named: name)?.perform(withItems: [file])
    }

    func trash(_ file: URL) -> Bool {
        (try? FileManager.default.trashItem(at: file, resultingItemURL: nil)) != nil
    }
}
