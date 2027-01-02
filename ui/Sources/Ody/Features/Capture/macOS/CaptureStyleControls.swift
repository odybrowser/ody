import OdyCapture
import OdyDomain
import SwiftUI

struct CaptureStyleMenu<Value: Hashable & CaseIterable & RawRepresentable<String>>: View {
    let title: String
    let symbol: String
    let value: Value
    let choose: @MainActor (Value) -> Void

    var body: some View {
        Menu {
            Picker(title, selection: Binding(get: { value }, set: choose)) {
                ForEach(Array(Value.allCases), id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: symbol).imageScale(.large)
        }
        .captureMenu().accessibilityLabel(title).accessibilityValue(value.rawValue).odyToolTip(title)
    }
}

struct CaptureNumberStepper: View {
    let model: CaptureEditorModel
    let mark: CaptureMark
    let palette: WindowTheme.PrimaryColorPalette

    var body: some View {
        HStack(spacing: 0) {
            CaptureStripButton(title: "Lower Number", symbol: "minus", width: 24, palette: palette) {
                model.edit { $0.renumber(mark.id, by: -1) }
            }
            Text("\(mark.number)").font(.system(size: 12, weight: .semibold).monospacedDigit())
                .frame(minWidth: 24).accessibilityLabel("Number").accessibilityValue("\(mark.number)")
            CaptureStripButton(title: "Raise Number", symbol: "plus", width: 24, palette: palette) {
                model.edit { $0.renumber(mark.id, by: 1) }
            }
        }
    }
}

extension View {
    func captureMenu(width: CGFloat = 36) -> some View {
        menuStyle(.borderlessButton).menuIndicator(.hidden).font(.system(size: 15, weight: .medium)).fixedSize()
            .frame(width: width, height: 36)
    }
}
