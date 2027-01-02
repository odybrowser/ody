import OdyCapture
import SwiftUI

struct CaptureColorPalette: View {
    let selected: CaptureColor
    let pick: (CaptureColor) -> Void

    var body: some View {
        VStack(spacing: 5) {
            ForEach(CaptureColor.swatches.indices, id: \.self) { row in
                HStack(spacing: 5) {
                    ForEach(CaptureColor.swatches[row], id: \.color) { name, swatch in
                        Button {
                            pick(swatch)
                        } label: {
                            Circle().fill(swatch.color).overlay { Circle().strokeBorder(.white.opacity(0.22)) }
                                .overlay {
                                    if selected == swatch {
                                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(swatch.takesLightInk ? .white : .black)
                                    }
                                }
                                .frame(width: 20, height: 20)
                        }
                        .buttonStyle(.plain).accessibilityLabel(name)
                        .accessibilityAddTraits(selected == swatch ? .isSelected : [])
                    }
                }
            }
        }
        .padding(10).background(.black).fixedSize()
    }
}
