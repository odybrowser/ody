import OdyCapture
import SwiftUI

struct CaptureSelectionList: View {
    let model: CaptureEditorModel
    let close: () -> Void

    var body: some View {
        let editing = model.editing
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(editing.document.ordered.reversed()) { mark in
                    Button {
                        model.edit { $0.pick(mark.id) }
                        close()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: mark.tool.symbol).frame(width: 18)
                            Text(editing.document.name(of: mark))
                            Spacer(minLength: 12)
                            if editing.selection == mark.id { Image(systemName: "checkmark") }
                        }
                        .font(.system(size: 13, weight: .medium)).padding(.horizontal, 8).frame(height: 28)
                        .background(
                            model.highlighted == mark.id ? CaptureCanvas.ink.opacity(0.35) : .clear,
                            in: RoundedRectangle(cornerRadius: 6)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(editing.selection == mark.id ? .isSelected : [])
                    .onHover { inside in
                        if inside {
                            model.highlighted = mark.id
                        } else if model.highlighted == mark.id {
                            model.highlighted = nil
                        }
                    }
                }
            }
            .padding(6)
        }
        .frame(minWidth: 190, maxHeight: 320).fixedSize(horizontal: false, vertical: true)
        .environment(\.colorScheme, .dark)
        .onDisappear { model.highlighted = nil }
    }
}
