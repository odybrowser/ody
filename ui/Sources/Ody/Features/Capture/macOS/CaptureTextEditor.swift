import OdyCapture
import SwiftUI

struct CaptureTextEditor: View {
    let model: CaptureEditorModel
    let transform: CGAffineTransform
    @FocusState private var typing: Bool

    var body: some View {
        if let mark = model.editing.document[model.editing.textEditing] {
            let frame = mark.bounds.applying(transform)
            if model.editing.document.redacts(mark) {
                Color.clear.frame(width: max(1, frame.width), height: max(1, frame.height))
                    .offset(x: frame.minX, y: frame.minY)
                    .popover(
                        isPresented: Binding(get: { true }, set: { if !$0 { model.endText() } }), arrowEdge: .bottom
                    ) {
                        field(mark).font(.system(size: 14)).frame(width: 220).padding(10)
                    }
            } else {
                let style = mark.style.scaled(by: transform.a)
                let padding = CaptureMark.padding(style)
                let isBoxed = style.text.isBoxed
                field(mark).font(Font(CaptureMark.font(style)))
                    .foregroundStyle(isBoxed ? Color(cgColor: style.color.ink) : style.color.color)
                    .frame(width: max(90, frame.width + 16 - padding.width * 2), alignment: .leading)
                    .padding(.horizontal, padding.width).padding(.vertical, padding.height)
                    .background(alignment: .topLeading) {
                        RoundedRectangle(cornerRadius: min(style.fontSize * 0.3, frame.height / 2))
                            .fill(isBoxed ? style.color.color : .clear)
                            .frame(width: frame.width, height: frame.height)
                    }
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
    }

    private func field(_ mark: CaptureMark) -> some View {
        TextField(
            "Text",
            text: Binding(
                get: { model.editing.document[mark.id]?.text ?? "" },
                set: { value in model.edit { $0.setText(value) } })
        )
        .textFieldStyle(.plain).focused($typing).id(mark.id)
        .onAppear { typing = true }.onSubmit { model.endText() }
    }
}
