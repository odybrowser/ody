import OdyCapture
import SwiftUI

struct CaptureMarkAccessibility: View {
    let model: CaptureEditorModel
    let transform: CGAffineTransform

    var body: some View {
        let editing = model.editing
        let step = 10 * editing.unit
        ZStack(alignment: .topLeading) {
            ForEach(editing.document.ordered) { mark in
                let frame = mark.bounds.applying(transform).insetBy(dx: -4, dy: -4)
                let bounds = mark.bounds.applying(CGAffineTransform(scaleX: 1 / editing.unit, y: 1 / editing.unit))
                Color.clear.frame(width: max(1, frame.width), height: max(1, frame.height))
                    .offset(x: frame.minX, y: frame.minY)
                    .accessibilityElement()
                    .accessibilityLabel(editing.document.name(of: mark))
                    .accessibilityValue(
                        "\(Int(bounds.width)) by \(Int(bounds.height)) at \(Int(bounds.minX)), \(Int(bounds.minY))"
                    )
                    .accessibilityAddTraits(editing.selection == mark.id ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { model.edit { $0.pick(mark.id) } }
                    .accessibilityAction(named: "Delete") { model.edit { $0.delete(mark.id) } }
                    .accessibilityAction(named: "Duplicate") { model.edit { $0.duplicate(mark.id) } }
                    .accessibilityAction(named: "Move Left") { move(mark, -step, 0) }
                    .accessibilityAction(named: "Move Right") { move(mark, step, 0) }
                    .accessibilityAction(named: "Move Up") { move(mark, 0, -step) }
                    .accessibilityAction(named: "Move Down") { move(mark, 0, step) }
                    .accessibilityAction(named: "Make Larger") { model.edit { $0.scale(mark.id, by: 1.1) } }
                    .accessibilityAction(named: "Make Smaller") { model.edit { $0.scale(mark.id, by: 0.9) } }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func move(_ mark: CaptureMark, _ x: CGFloat, _ y: CGFloat) {
        model.edit { $0.move(mark.id, by: CGSize(width: x, height: y)) }
    }
}
