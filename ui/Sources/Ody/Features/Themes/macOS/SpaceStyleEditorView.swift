import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct SpaceStyleEditorView: View {
    static let size = CGSize(width: 356, height: 508)
    private static let pad: CGFloat = 340

    let editor: SpaceStyleEditor
    @Binding var presetPage: Int
    let update: ((inout SpaceStyleEditor) -> SpaceStyleEditor.State?) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ColorPad(editor: editor, update: update)
                .frame(width: Self.pad, height: Self.pad)
                .offset(x: 8, y: 8)
            PresetRow(page: $presetPage, update: update)
                .frame(width: Self.size.width, height: 32)
                .offset(y: 364)
            IntensityWave(editor: editor, update: update)
                .frame(width: 224, height: 44)
                .offset(x: 18, y: 430)
            NoiseDial(editor: editor, update: update)
                .frame(width: 84, height: 80)
                .offset(x: 258, y: 412)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(WindowMaterial(material: .popover, blendingMode: .behindWindow, state: .active))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onChange(of: editor.detents) {
            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        }
    }
}

private struct ColorPad: View {
    let editor: SpaceStyleEditor
    let update: ((inout SpaceStyleEditor) -> SpaceStyleEditor.State?) -> Void
    @State private var isDragging = false

    var body: some View {
        let unit: CGFloat = 170
        ZStack {
            DotGrid()
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            let point = CGPoint(
                                x: (value.location.x - unit) / unit, y: (value.location.y - unit) / unit)
                            update {
                                $0.didDragColorKnob(to: point)
                                return nil
                            }
                        }
                        .onEnded { _ in
                            isDragging = false
                            update { $0.didEndGesture() }
                        })
            if editor.state.primaryColor == nil {
                Text(SpaceStyleEditor.emptyStateText)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .allowsHitTesting(false)
            }
            let knobs = editor.knobs
            ZStack {
                ForEach(knobs.indices.reversed(), id: \.self) { index in
                    ColorKnob(color: knobs[index].color, isPrimary: index == 0)
                        .position(x: unit + knobs[index].point.x * unit, y: unit + knobs[index].point.y * unit)
                }
            }
            .allowsHitTesting(false)
            .animation(
                isDragging ? nil : .spring(response: 0.25, dampingFraction: 0.9),
                value: knobs.map { [$0.point.x, $0.point.y] })
            AppearanceToggle(override: editor.state.windowAppearance) { name in
                AppAppearance.set(name)
                update { $0.didClearWindowAppearance() }
            }
            .position(x: 170, y: 40)
            HStack(spacing: 8) {
                PadButton(symbol: "minus", help: "Remove color", label: "Remove", isEnabled: editor.canRemoveColor) {
                    update { $0.didRemoveColor() }
                }
                PadButton(symbol: "plus", help: "Add color", label: "Add", isEnabled: editor.canAddColor) {
                    update { $0.didAddColor() }
                }
            }
            .position(x: 170, y: 308)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 4.25
            var dots = Path()
            var y = spacing / 2
            while y < size.height {
                var x = spacing / 2
                while x < size.width {
                    dots.addEllipse(in: CGRect(x: x - 0.5, y: y - 0.5, width: 1, height: 1))
                    x += spacing
                }
                y += spacing
            }
            context.fill(dots, with: .style(.primary.opacity(0.14)))
        }
        .background(.primary.opacity(0.03))
    }
}

private struct ColorKnob: View {
    let color: EditorColor
    let isPrimary: Bool

    var body: some View {
        let (disc, ring): (CGFloat, CGFloat) = isPrimary ? (35, 5) : (21, 3)
        Circle()
            .fill(Color(nsColor: color.nsColor))
            .frame(width: disc, height: disc)
            .padding(ring)
            .background(.white, in: Circle())
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
    }
}

private struct AppearanceToggle: View {
    let override: WindowTheme.AppearanceBased<WindowTheme.Appearance>?
    let select: (NSAppearance.Name?) -> Void
    @State private var appAppearance = NSApp.appearance?.name
    @State private var effectiveAppearance = NSApp.effectiveAppearance

    var body: some View {
        let selected = override?.resolved(against: effectiveAppearance) ?? appAppearance
        HStack(spacing: 8) {
            PadButton(symbol: "sparkles", help: "Automatic Appearance", isSelected: selected == nil) { select(nil) }
            PadButton(symbol: "sun.max", help: "Light Appearance", isSelected: selected == .aqua) { select(.aqua) }
            PadButton(symbol: "moon.stars", help: "Dark Appearance", isSelected: selected == .darkAqua) {
                select(.darkAqua)
            }
        }
        .onReceive(NSApp.publisher(for: \.appearance)) { appAppearance = $0?.name }
        .onReceive(NSApp.publisher(for: \.effectiveAppearance)) { effectiveAppearance = $0 }
    }
}

private struct PadButton: View {
    let symbol: String
    let help: String
    var label: String?
    var isSelected = false
    var isEnabled = true
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 32, height: 32)
                .background(
                    .primary.opacity(isSelected || (isHovered && isEnabled) ? 0.1 : 0),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary.opacity(isEnabled ? 0.8 : 0.25))
        .disabled(!isEnabled)
        .onHover { isHovered = $0 }
        .odyToolTip(help)
        .accessibilityLabel(label ?? help)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
