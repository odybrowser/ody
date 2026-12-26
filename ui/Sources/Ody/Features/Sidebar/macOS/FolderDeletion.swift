import AppKit
import SwiftUI

@MainActor
enum FolderDeletion {
    struct Subject {
        let title: String
        let isLive: Bool
        let isEmpty: Bool
    }

    struct Host {
        let window: () -> NSWindow?
        let subject: (UUID) -> Subject?
        let delete: (UUID) -> Void
    }

    static func confirm(_ ids: ArraySlice<UUID>, with host: Host) {
        for index in ids.indices {
            let id = ids[index]
            guard let folder = host.subject(id) else { continue }
            if folder.isLive {
                guard let window = host.window() else { return }
                DialogSheet.present(on: window, onDismiss: { confirm(ids[(index + 1)...], with: host) }) { dismiss in
                    DeleteLiveFolderDialog(title: folder.title, cancel: dismiss) {
                        host.delete(id)
                        dismiss()
                    }
                }
                return
            }
            if !folder.isEmpty {
                let alert = NSAlert()
                alert.messageText = "Delete your “\(folder.title)” folder?"
                alert.informativeText = "This will archive all the tabs and folders inside it."
                alert.addButton(withTitle: "Delete")
                alert.addButton(withTitle: "Cancel")
                guard alert.runModal() == .alertFirstButtonReturn else { continue }
            }
            host.delete(id)
        }
    }
}
