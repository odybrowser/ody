import OdyCapture
import OdyDomain
import SwiftUI

struct CaptureColorButton: View {
    let color: CaptureColor
    let pick: (CaptureColor) -> Void
    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            Circle().fill(color.color).overlay { Circle().strokeBorder(.white.opacity(0.35)) }
                .frame(width: 20, height: 20).frame(width: 36, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("Color").accessibilityValue(color.name).odyToolTip("Color")
        .popover(isPresented: $isOpen, arrowEdge: .top) {
            CaptureColorPalette(selected: color) { swatch in
                pick(swatch)
                isOpen = false
            }
        }
    }
}

struct CaptureThicknessPicker: View {
    let width: CGFloat
    var values = CaptureMarkStyle.widths
    var title = "Thickness"
    let palette: WindowTheme.PrimaryColorPalette
    let choose: (CGFloat) -> Void

    var body: some View {
        let widths = values
        let current = widths.indices.min { abs(widths[$0] - width) < abs(widths[$1] - width) }
        HStack(spacing: 0) {
            ForEach(widths.indices, id: \.self) { index in
                Button {
                    choose(widths[index])
                } label: {
                    Circle().frame(width: 4 + CGFloat(index) * 2.4, height: 4 + CGFloat(index) * 2.4)
                        .frame(width: 24, height: 36)
                        .background(
                            current == index ? palette.captureActive : .clear, in: RoundedRectangle(cornerRadius: 6)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("\(title) \(index + 1) of \(widths.count)")
                .accessibilityAddTraits(current == index ? .isSelected : [])
            }
        }
        .odyToolTip(title)
    }
}

struct CaptureSettingSlider: View {
    let title: String
    let value: CGFloat
    let range: ClosedRange<CGFloat>
    var isPercent = false
    let editing: (Bool) -> Void
    let set: @MainActor (CGFloat) -> Void

    private var reading: String { isPercent ? "\(Int((value * 100).rounded()))%" : "\(Int(value.rounded()))" }

    var body: some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 11, weight: .medium)).lineLimit(1).fixedSize()
            Slider(value: Binding(get: { value }, set: set), in: range, onEditingChanged: editing)
                .controlSize(.small).frame(width: 96)
                .accessibilityLabel(title).accessibilityValue(reading)
            Text(reading).font(.system(size: 11, weight: .medium).monospacedDigit()).lineLimit(1)
                .frame(width: 36, alignment: .trailing).accessibilityHidden(true)
        }
        .padding(.horizontal, 6).frame(height: 36)
    }
}
