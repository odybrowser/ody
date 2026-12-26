import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct PresetRow: View {
    @Binding var page: Int
    let update: ((inout SpaceStyleEditor) -> SpaceStyleEditor.State?) -> Void

    private static let pitch: CGFloat = 29.5
    private static let pageWidth = pitch * 9

    var body: some View {
        let pages = SpaceStyleEditor.presetPages
        ZStack(alignment: .topLeading) {
            pageButton("chevron.left", label: "Move to previous preset page.", to: page - 1)
                .position(x: 24.5, y: 16)
            HStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { index in
                    HStack(spacing: 0) {
                        ForEach(pages[index], id: \.self) { set in
                            Swatch(set: set) { update { $0.didSelectColorSet(set) } }
                                .frame(width: Self.pitch, height: 32)
                        }
                    }
                }
            }
            .offset(x: -CGFloat(page) * Self.pageWidth)
            .frame(width: Self.pageWidth, height: 32, alignment: .leading)
            .clipped()
            .offset(x: 48 - (Self.pitch - 24) / 2)
            pageButton("chevron.right", label: "Move to next preset page.", to: page + 1)
                .position(x: 331.5, y: 16)
        }
    }

    private func pageButton(_ symbol: String, label: String, to target: Int) -> some View {
        let isEnabled = SpaceStyleEditor.presetPages.indices.contains(target)
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.63)) { page = target }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary.opacity(isEnabled ? 0.6 : 0.2))
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

private struct Swatch: View {
    let set: SpaceStyleEditor.ColorSet
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: set.colors.map { Color(nsColor: $0.nsColor) }, startPoint: .topLeading,
                        endPoint: .bottomTrailing)
                )
                .overlay(Circle().strokeBorder(.black.opacity(0.08), lineWidth: 1))
                .frame(width: 24, height: 24)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Set space color")
    }
}

struct IntensityWave: View {
    let editor: SpaceStyleEditor
    let update: ((inout SpaceStyleEditor) -> SpaceStyleEditor.State?) -> Void

    var body: some View {
        let value = editor.state.intensityFactor
        let hasColor = editor.state.primaryColor != nil
        let knob = CGSize(width: 12 + 14 * value, height: 45 + 13 * value)
        let knobX = knob.width / 2 + (224 - knob.width) * value
        ZStack(alignment: .leading) {
            Capsule()
                .fill(.primary.opacity(0.08))
                .frame(height: 16)
            Wave(amplitude: 15 * value)
                .stroke(.primary.opacity(hasColor ? 0.2 : 0.15), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            if hasColor {
                Wave(amplitude: 15 * value)
                    .stroke(.primary.opacity(0.55), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .mask(alignment: .leading) { Rectangle().frame(width: knobX) }
                Capsule()
                    .fill(.white)
                    .frame(width: knob.width, height: knob.height)
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                    .position(x: knobX, y: 22)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    let value = (drag.location.x - 12) / 200
                    update {
                        $0.didUpdateIntensityFactor(value)
                        return nil
                    }
                }
                .onEnded { _ in update { $0.didEndGesture() } }
        )
        .allowsHitTesting(hasColor)
        .odyToolTip("Intensity")
        .accessibilityElement()
        .accessibilityLabel("Intensity")
        .accessibilityValue("\(Int((value * 100).rounded()))%")
    }
}

private struct Wave: Shape {
    let amplitude: CGFloat

    func path(in rect: CGRect) -> Path {
        let padding: CGFloat = 8
        let period: CGFloat = 38
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + padding, y: rect.midY))
        var x = rect.minX + padding
        while x <= rect.maxX - padding {
            path.addLine(
                to: CGPoint(x: x, y: rect.midY - sin((x - rect.minX - padding) / period * 2 * .pi) * amplitude))
            x += 1
        }
        return path
    }
}

struct NoiseDial: View {
    let editor: SpaceStyleEditor
    let update: ((inout SpaceStyleEditor) -> SpaceStyleEditor.State?) -> Void
    @State private var isDragging = false
    @Environment(\.displayScale) private var displayScale

    private static let radius: CGFloat = 32
    private static let centre = CGPoint(x: 42, y: 40)

    var body: some View {
        let state = editor.state
        let hasColor = state.primaryColor != nil
        let noise = state.noiseFactor
        ZStack {
            ForEach(0..<20, id: \.self) { index in
                let fraction = Double(index) / 20
                let angle = (fraction * 360 - 90) * .pi / 180
                Circle()
                    .fill(.primary.opacity(hasColor && noise > 0 && fraction <= noise ? 0.6 : 0.2))
                    .frame(width: 5, height: 5)
                    .position(
                        x: Self.centre.x + cos(angle) * Self.radius, y: Self.centre.y + sin(angle) * Self.radius)
            }
            disc(hasColor && noise > 0 ? state.overlay : nil)
                .frame(width: 39, height: 39)
                .position(Self.centre)
            if hasColor {
                Capsule()
                    .fill(.white)
                    .frame(width: 8, height: 16)
                    .shadow(color: .black.opacity(0.2), radius: 1)
                    .offset(y: -Self.radius)
                    .rotationEffect(.degrees(noise * 360))
                    .position(Self.centre)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    guard isDragging || hypot(drag.translation.width, drag.translation.height) > 3 else { return }
                    isDragging = true
                    let value = fraction(at: drag.location)
                    update { $0.didUpdateNoiseFactor(value, .drag) }
                }
                .onEnded { drag in
                    if isDragging {
                        isDragging = false
                        return update { $0.didEndGesture() }
                    }
                    let distance = hypot(drag.location.x - Self.centre.x, drag.location.y - Self.centre.y)
                    if distance <= 19.5 {
                        update { $0.didTapNoiseKnob() }
                    } else {
                        let value = fraction(at: drag.location)
                        update { $0.didUpdateNoiseFactor(value, .dialClick) }
                    }
                }
        )
        .allowsHitTesting(hasColor)
        .odyToolTip("Cycle noise texture")
        .accessibilityElement()
        .accessibilityLabel("Cycle noise texture")
        .accessibilityValue("\(Int((noise * 100).rounded()))%")
    }

    private func fraction(at point: CGPoint) -> Double {
        var fraction = (atan2(point.y - Self.centre.y, point.x - Self.centre.x) + .pi / 2) / (2 * .pi)
        if fraction < 0 { fraction += 1 }
        return fraction
    }

    @ViewBuilder private func disc(_ overlay: WindowTheme.Overlay?) -> some View {
        if let overlay {
            Circle()
                .fill(.primary.opacity(0.2))
                .overlay {
                    Image(decorative: WindowTexture.image(overlay), scale: displayScale)
                        .resizable(resizingMode: .tile)
                        .blendMode(.multiply)
                }
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.2), lineWidth: 1))
        } else {
            Circle().strokeBorder(.primary.opacity(0.2), lineWidth: 1)
        }
    }
}
