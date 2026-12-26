import SwiftUI

struct CaptureColorPalette: View {
    let selected: Color
    let pick: (Color) -> Void

    private static func swatch(_ rgb: UInt32) -> Color {
        Color(
            .sRGB, red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
            blue: Double(rgb & 255) / 255)
    }
    static let orange = swatch(0xff994e)
    private static let colors: [[(String, Color)]] = [
        [
            ("Black", .black), ("Yellow", swatch(0xffd336)), ("Orange", orange), ("Red", swatch(0xf53615)),
            ("Mint", swatch(0x00ec8d)), ("Green", swatch(0x0e7a01)),
        ],
        [
            ("White", .white), ("Gray", swatch(0xbbbbbb)), ("Magenta", swatch(0xc0009f)),
            ("Cyan", swatch(0x00cbf8)), ("Blue", swatch(0x3239fb)),
        ],
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 5) {
                ForEach(Self.colors.indices, id: \.self) { row in
                    HStack(spacing: 5) {
                        ForEach(Self.colors[row], id: \.0) { name, swatch in
                            Button {
                                pick(swatch)
                            } label: {
                                Circle().fill(swatch).overlay { Circle().strokeBorder(.white.opacity(0.22)) }
                                    .overlay {
                                        if selected == swatch {
                                            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                                                .foregroundStyle(
                                                    ["Black", "Blue", "Green", "Magenta"].contains(name)
                                                        ? .white : .black)
                                        }
                                    }
                                    .frame(width: 20, height: 20)
                            }.buttonStyle(.plain).accessibilityLabel(name)
                        }
                    }
                }
            }.padding(10).background(.black, in: RoundedRectangle(cornerRadius: 8))
            Path { path in
                path.move(to: .zero)
                path.addLine(to: CGPoint(x: 14, y: 0))
                path.addLine(to: CGPoint(x: 7, y: 7))
                path.closeSubpath()
            }.fill(.black).frame(width: 14, height: 7)
        }.fixedSize()
    }
}
