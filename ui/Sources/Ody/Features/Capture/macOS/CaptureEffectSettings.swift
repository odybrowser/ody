import OdyCapture
import SwiftUI

struct CaptureEffectSettings: View {
    let model: CaptureEditorModel
    let kind: CaptureMark.Kind

    var body: some View {
        let editing = model.editing
        let effects = editing.effects
        let shared = editing.document.marks(of: kind).count > 1
        if kind == .spotlight {
            Menu {
                Picker(
                    "Shape",
                    selection: Binding(
                        get: { editing.style.shape },
                        set: { shape in model.edit { $0.restyle { $0.shape = shape } } })
                ) {
                    ForEach(SpotlightShape.allCases, id: \.self) { shape in
                        Label(shape.rawValue, systemImage: shape.symbol).tag(shape)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                Image(systemName: editing.style.shape.symbol)
            }
            .captureMenu().accessibilityLabel("Spotlight Shape").accessibilityValue(editing.style.shape.rawValue)
            .odyToolTip("Spotlight Shape")
            CaptureSettingSlider(
                title: shared ? "Backdrop · all spotlights" : "Backdrop", value: effects.backdrop,
                range: CaptureEffects.backdropRange, isPercent: true, editing: scrub
            ) { value in model.edit { $0.setEffects { $0.backdrop = value } } }
        } else {
            Menu {
                Section("Use Black Out for sensitive text") {
                    Picker(
                        "Style",
                        selection: Binding(
                            get: { effects.redaction },
                            set: { style in model.edit { $0.setEffects { $0.redaction = style } } })
                    ) {
                        ForEach(RedactionStyle.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.inline)
                }
            } label: {
                Image(systemName: "checkerboard.rectangle")
            }
            .captureMenu()
            .accessibilityLabel(shared ? "Redaction Style, all redactions" : "Redaction Style")
            .accessibilityValue(effects.redaction.rawValue).odyToolTip("Redaction Style")
            if effects.redaction == .blackOut {
                if shared {
                    Text("All redactions").font(.system(size: 11, weight: .medium)).padding(.horizontal, 6)
                }
            } else {
                CaptureSettingSlider(
                    title: shared ? "All redactions" : "Strength", value: effects.strength,
                    range: CaptureEffects.strengthRange, editing: scrub
                ) { value in model.edit { $0.setEffects { $0.strength = value.rounded() } } }
            }
        }
    }

    private func scrub(_ began: Bool) {
        model.edit { began ? $0.beginChange() : $0.endChange() }
    }
}
