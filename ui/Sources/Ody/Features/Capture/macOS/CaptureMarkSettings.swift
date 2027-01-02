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
                if editing.selected != nil {
                    CaptureStripButton(
                        title: "Fill", symbol: "square.lefthalf.filled", isActive: style.isFilled, palette: palette
                    ) { restyle { $0.isFilled.toggle() } }
                }
                if style.isFilled { opacity(style) } else { thickness(style) }
            case .ellipse, .line:
                color(style)
                thickness(style)
            case .arrow:
                color(style)
                thickness(style)
                CaptureStyleMenu(title: "Arrow Style", symbol: style.arrow.symbol, value: style.arrow) { arrow in
                    restyle { $0.arrow = arrow }
                }
            case .pen, .highlighter:
                color(style)
                thickness(style)
                if editing.context == .highlighter { opacity(style) }
                if editing.tool.drawsFreehand {
                    CaptureStripButton(
                        title: editing.isCanvasLocked ? "Unlock Canvas" : "Lock Canvas",
                        symbol: editing.isCanvasLocked ? "lock.fill" : "lock.open", palette: palette
                    ) { model.edit { $0.toggleCanvasLock() } }
                }
            case .text:
                color(style)
                Menu {
                    ForEach(CaptureMarkStyle.fontSizes, id: \.self) { size in
                        Button("\(Int(size)) pt") { restyle { $0.fontSize = size } }
                    }
                } label: {
                    Text("\(Int(style.fontSize.rounded())) pt").font(.system(size: 12, weight: .medium))
                }
                .captureMenu(width: 58).accessibilityLabel("Text Size").odyToolTip("Text Size")
                CaptureStyleMenu(title: "Text Style", symbol: "textformat", value: style.text) { text in
                    restyle { $0.text = text }
                }
            case .counter:
                if let mark = editing.selected { CaptureNumberStepper(model: model, mark: mark, palette: palette) }
                color(style)
                CaptureThicknessPicker(
                    width: style.fontSize, values: CaptureMarkStyle.badgeSizes, title: "Size", palette: palette
                ) { size in restyle { $0.fontSize = size } }
                CaptureStyleMenu(title: "Badge Style", symbol: style.badge.symbol, value: style.badge) { badge in
                    restyle { $0.badge = badge }
                }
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

    private func restyle(_ change: (inout CaptureMarkStyle) -> Void) {
        model.edit { $0.restyle(change) }
    }

    private func color(_ style: CaptureMarkStyle) -> some View {
        CaptureColorButton(color: style.color) { swatch in restyle { $0.color = swatch } }
    }

    private func thickness(_ style: CaptureMarkStyle) -> some View {
        CaptureThicknessPicker(width: style.width, palette: palette) { width in restyle { $0.width = width } }
    }

    private func opacity(_ style: CaptureMarkStyle) -> some View {
        CaptureSettingSlider(title: "Opacity", value: style.opacity, range: 0.1...1, isPercent: true) { began in
            model.edit { began ? $0.beginChange() : $0.endChange() }
        } set: { value in
            restyle { $0.opacity = value }
        }
    }
}
