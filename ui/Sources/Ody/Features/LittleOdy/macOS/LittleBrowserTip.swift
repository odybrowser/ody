import SwiftUI

struct LittleBrowserTip: View {
    let dismiss: () -> Void
    @State private var isCloseHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            (Text("Links Open in ") + Text("Little Ody").font(.system(size: 13, weight: .bold)).italic())
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
            WrappedLabel(maxWidth: 260) {
                Text("Click “Open in” to move this page in a full window, or ⌘W to close")
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .padding([.leading, .vertical], 10)
        .padding(.trailing, 27)
        .overlay(alignment: .topTrailing) {
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(.white.opacity(0.4))
                    .frame(width: 27, height: 27)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(.white.opacity(isCloseHovered ? 0.15 : 0))
                            .padding(4)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isCloseHovered = $0 }
            .accessibilityLabel("Close")
        }
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.displayP3, red: 0.192, green: 0.224, blue: 0.984))
                .shadow(color: .black.opacity(0.3), radius: 5, y: 1)
        )
    }
}

private struct WrappedLabel: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
