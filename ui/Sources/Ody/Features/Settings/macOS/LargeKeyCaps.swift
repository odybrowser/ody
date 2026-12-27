import SwiftUI

struct LargeKeyCaps: View {
    static let smile = "smile"

    @Environment(\.colorScheme) private var scheme
    let symbols: [String]
    let inConflict: Bool

    var body: some View {
        let count = max(symbols.count, 2)
        let side = min(65, (201 - 3 * CGFloat(count - 1)) / CGFloat(count))
        HStack(spacing: 3) {
            ForEach(Array((symbols.isEmpty ? ["", ""] : symbols).enumerated()), id: \.offset) { cap($0.element, side) }
        }
        .opacity(symbols.isEmpty ? 0.4 : 1)
    }

    private func cap(_ symbol: String, _ side: CGFloat) -> some View {
        let scale = side / 65
        let border = inConflict ? Color(red: 0.945, green: 0.333, blue: 0.337) : Color(red: 0, green: 0.478, blue: 1)
        let rim, lip: Color
        let face: [Color]
        if inConflict {
            rim = Color(red: 0.96, green: 0.46, blue: 0.47)
            lip = Color(red: 0.88, green: 0.28, blue: 0.28)
            face = [Color(red: 1, green: 0.867, blue: 0.863), Color(red: 0.992, green: 0.816, blue: 0.816)]
        } else if scheme == .dark {
            rim = Color(red: 0.08, green: 0.43, blue: 0.88)
            lip = Color(red: 0.07, green: 0.39, blue: 0.8)
            face = [Color(red: 0.82, green: 0.88, blue: 0.98), Color(red: 0.74, green: 0.82, blue: 0.94)]
        } else {
            rim = Color(red: 0.239, green: 0.557, blue: 1)
            lip = Color(red: 0.216, green: 0.506, blue: 0.91)
            face = [Color(red: 0.843, green: 0.902, blue: 1), Color(red: 0.773, green: 0.855, blue: 0.98)]
        }
        let shape = RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
        return ZStack(alignment: .top) {
            shape.fill(lip)
            ZStack {
                shape.fill(rim)
                RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                    .fill(LinearGradient(colors: face, startPoint: .top, endPoint: .bottom))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                            .strokeBorder(.white.opacity(0.5), lineWidth: 1)
                    )
                    .padding([.top, .horizontal], 4.5 * scale)
                    .padding(.bottom, 1.5 * scale)
                if symbol == Self.smile {
                    Smile().stroke(border, style: StrokeStyle(lineWidth: 4 * scale, lineCap: .round)).frame(
                        width: 20 * scale, height: 22 * scale)
                } else {
                    Text(symbol)
                        .font(.system(size: (symbol.count > 1 ? 22 : 32) * scale, weight: .semibold, design: .rounded))
                        .foregroundStyle(border)
                }
            }
            .offset(y: 1.5 * scale)
            .padding(.bottom, 8 * scale)
            shape.strokeBorder(border, lineWidth: 1)
        }
        .frame(width: side, height: side + 0.5)
    }
}

private struct Smile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in [0.27, 0.73] {
            path.move(to: CGPoint(x: rect.width * x, y: 0))
            path.addLine(to: CGPoint(x: rect.width * x, y: rect.height * 0.40))
        }
        path.move(to: CGPoint(x: 0, y: rect.height * 0.83))
        path.addQuadCurve(
            to: CGPoint(x: rect.width, y: rect.height * 0.83),
            control: CGPoint(x: rect.width / 2, y: rect.height * 1.09)
        )
        return path
    }
}
