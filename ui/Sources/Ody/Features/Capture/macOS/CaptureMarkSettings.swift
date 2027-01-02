import OdyCapture
import OdyDomain
import SwiftUI

struct CaptureMarkSettings: View {
    let model: CaptureEditorModel
    let palette: WindowTheme.PrimaryColorPalette

    var body: some View {
        let editing = model.editing
        let style = editing.style
        HStack(spacing: 2) {
            switch editing.context {
            case .rectangle:
                color(style)
                CaptureStripButton(title: "Fill", symbol: "square.fill", isActive: style.isFilled, palette: palette) {
                    model.edit { $0.restyle { $0.isFilled.toggle() } }
                }
                if style.isFilled { opacity(style) } else { thickness(style) }
            case .ellipse, .arrow:
                color(style)
                thickness(style)
            case .pen:
                color(style)
                thickness(style)
                if editing.tool == .pen {
                    CaptureStripButton(
                        title: editing.isCanvasLocked ? "Unlock Canvas" : "Lock Canvas",
                        symbol: editing.isCanvasLocked ? "lock.fill" : "lock.open", palette: palette
                    ) { model.edit { $0.toggleCanvasLock() } }
                }
            case .text:
                color(style)
                Menu {
                    ForEach(CaptureMarkStyle.fontSizes, id: \.self) { size in
                        Button("\(Int(size)) pt") { model.edit { $0.restyle { $0.fontSize = size } } }
                    }
                } label: {
                    Text("\(Int(style.fontSize.rounded())) pt").font(.system(size: 12, weight: .medium))
                }
                .captureMenu(width: 58).accessibilityLabel("Text Size").odyToolTip("Text Size")
            case .redact: CaptureEffectSettings(model: model, kind: .redact)
            case .spotlight: CaptureEffectSettings(model: model, kind: .spotlight)
            case .image:
                opacity(style)
                Button("Reset Size") {
                    if let mark = editing.selected { model.resetSize(mark) }
                }
                .buttonStyle(.plain).font(.system(size: 12, weight: .medium)).padding(.horizontal, 8)
                .frame(height: 36)
            case nil: EmptyView()
            }
            if let mark = editing.selected {
                CaptureStripDivider()
                CaptureStripButton(title: "Duplicate", symbol: "plus.square.on.square", palette: palette) {
                    model.edit { $0.duplicate(mark.id) }
                }
                CaptureStripButton(title: "Delete", symbol: "trash", palette: palette) {
                    model.edit { $0.delete(mark.id) }
                }
            }
        }
    }

    private func color(_ style: CaptureMarkStyle) -> some View {
        CaptureColorButton(color: style.color) { swatch in model.edit { $0.restyle { $0.color = swatch } } }
    }

    private func thickness(_ style: CaptureMarkStyle) -> some View {
        CaptureThicknessPicker(width: style.width, palette: palette) { width in
            model.edit { $0.restyle { $0.width = width } }
        }
    }

    private func opacity(_ style: CaptureMarkStyle) -> some View {
        CaptureSettingSlider(title: "Opacity", value: style.opacity, range: 0.1...1, isPercent: true) { began in
            model.edit { began ? $0.beginChange() : $0.endChange() }
        } set: { value in
            model.edit { $0.restyle { $0.opacity = value } }
        }
    }
}

extension View {
    func captureMenu(width: CGFloat = 36) -> some View {
        menuStyle(.borderlessButton).menuIndicator(.hidden).font(.system(size: 15, weight: .medium)).fixedSize()
            .frame(width: width, height: 36)
    }
}
