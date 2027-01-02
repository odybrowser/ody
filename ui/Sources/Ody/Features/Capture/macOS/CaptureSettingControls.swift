import OdyCapture
import OdyDomain
import SwiftUI

struct CaptureDropdown<Preview: View, Choices: View>: View {
    let title: String
    let value: String
    @ViewBuilder let preview: Preview
    @ViewBuilder let choices: (_ close: @escaping () -> Void) -> Choices
    @State private var isOpen = false

    var body: some View {
        Button {
            isOpen = true
        } label: {
            HStack(spacing: 3) {
                preview.frame(width: 20, height: 20)
                Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold)).opacity(0.6)
            }
            .padding(.horizontal, 6).frame(height: 28).background(.white.opacity(0.1), in: Capsule())
            .padding(.horizontal, 2).frame(height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(value).odyToolTip(title)
        .popover(isPresented: $isOpen, arrowEdge: .top) {
            choices { isOpen = false }.environment(\.colorScheme, .dark)
        }
    }
}

struct CaptureColorButton: View {
    let color: CaptureColor
    let pick: (CaptureColor) -> Void

    var body: some View {
        CaptureDropdown(title: "Color", value: color.name) {
            Circle().fill(color.color).overlay { Circle().strokeBorder(.white.opacity(0.35)) }
                .frame(width: 16, height: 16)
        } choices: { close in
            CaptureColorPalette(selected: color) { swatch in
                pick(swatch)
                close()
            }
        }
    }
}

struct CaptureSizeButton: View {
    let size: CGFloat
    var values = CaptureMarkStyle.widths
    var title = "Thickness"
    var sample = CaptureSizeSample.line
    let choose: (CGFloat) -> Void

    var body: some View {
        let current = values.indices.min { abs(values[$0] - size) < abs(values[$1] - size) } ?? 0
        CaptureDropdown(title: title, value: "\(current + 1) of \(values.count)") {
            sample.view(current, slanted: true)
        } choices: { close in
            CaptureSizeChoices(title: title, count: values.count, current: current, sample: sample) { index in
                choose(values[index])
                close()
            }
        }
    }
}

struct CaptureSizeChoices: View {
    let title: String
    let count: Int
    let current: Int
    let sample: CaptureSizeSample
    let choose: (Int) -> Void

    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { index in
                Button {
                    choose(index)
                } label: {
                    HStack(spacing: 10) {
                        sample.view(index, slanted: false).frame(width: 40, height: 22)
                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                            .opacity(current == index ? 1 : 0)
                    }
                    .padding(.horizontal, 10).frame(height: 28)
                    .background(current == index ? .white.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("\(title) \(index + 1) of \(count)")
                .accessibilityAddTraits(current == index ? .isSelected : [])
            }
        }
        .padding(6).foregroundStyle(.white).background(.black).fixedSize()
    }
}

enum CaptureSizeSample {
    case line, dot

    @ViewBuilder
    func view(_ index: Int, slanted: Bool) -> some View {
        switch self {
        case .dot: Circle().frame(width: 4 + CGFloat(index) * 3, height: 4 + CGFloat(index) * 3)
        case .line:
            Capsule().frame(width: slanted ? 18 : 40, height: 1 + CGFloat(index) * 1.2)
                .rotationEffect(.degrees(slanted ? -45 : 0))
        }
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
