import SwiftUI

struct SiteControlsBadge: View {
    let symbol: String
    let font: Font
    let size: CGFloat
    let opacity: Double

    var body: some View {
        Circle()
            .fill(.tint.opacity(opacity))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(font)
                    .foregroundStyle(.black)
                    .blendMode(.destinationOut)
            }
            .compositingGroup()
    }
}
