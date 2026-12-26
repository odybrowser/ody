import AppKit
import SwiftUI

@MainActor
enum FolderDeletion {
    static func confirm(_ folder: SidebarFolder, in model: WindowModel) {
        confirm([folder.id], in: model)
    }

    static func confirm(_ ids: ArraySlice<UUID>, in model: WindowModel) {
        for index in ids.indices {
            guard let folder = model.state.tree.folder(ids[index]) else { continue }
            if folder.gitHub != nil {
                guard let window = model.window else { return }
                DialogSheet.present(on: window, onDismiss: { confirm(ids[(index + 1)...], in: model) }) { dismiss in
                    DeleteLiveFolderDialog(title: folder.displayTitle, cancel: dismiss) {
                        model.deleteFolder(folder.id)
                        dismiss()
                    }
                }
                return
            }
            if !(model.state.tree[folder.id]?.childIDs.isEmpty ?? true) {
                let alert = NSAlert()
                alert.messageText = "Delete your “\(folder.displayTitle)” folder?"
                alert.informativeText = "This will archive all the tabs and folders inside it."
                alert.addButton(withTitle: "Delete")
                alert.addButton(withTitle: "Cancel")
                guard alert.runModal() == .alertFirstButtonReturn else { continue }
            }
            model.deleteFolder(folder.id)
        }
    }
}
