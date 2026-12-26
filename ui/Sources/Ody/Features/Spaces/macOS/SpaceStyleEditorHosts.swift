import OdyApplication
import SwiftUI

struct WindowSpaceStyleEditorView: View {
    let spaces: SpaceEditorController

    var body: some View {
        if let editor = spaces.styling?.editor {
            SpaceStyleEditorView(
                editor: editor, presetPage: Bindable(spaces).presetPage, update: { spaces.updateStyleEditor($0) })
        }
    }
}

struct SpaceCreationStyleEditorView: View {
    let spaces: SpaceEditorController

    var body: some View {
        if let editor = spaces.creation?.styleEditor {
            SpaceStyleEditorView(
                editor: editor, presetPage: Bindable(spaces).presetPage, update: { spaces.updateCreationStyle($0) })
        }
    }
}
