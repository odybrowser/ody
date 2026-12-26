import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

extension TextInputDialog {
    @MainActor
    static func renameSpace(_ space: SpaceEntry, on window: NSWindow, with editor: SpaceEditorController) {
        DialogSheet.present(on: window) { dismiss in
            TextInputDialog(
                title: "Rename “\(Text(verbatim: space.name).foregroundStyle(.blue))”",
                text: space.name, placeholder: "Space name", confirmTitle: "Rename", isValidWhenEmpty: false
            ) { name in
                editor.rename(space.id, to: name.trimmingCharacters(in: .whitespacesAndNewlines))
                dismiss()
            } onCancel: {
                dismiss()
            }
        }
    }
}
