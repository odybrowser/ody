import SwiftUI

struct FavoritesHint: View {
    let isTargeted: Bool
    let dismiss: (() -> Void)?
    @Environment(\.theme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(spacing: 4) {
            Image(systemName: "star.circle.fill")
                .font(.system(size: 17))
                .padding(.bottom, 2)
                .accessibilityHidden(true)
            Text("Drag to add Favorites")
                .font(.system(size: 13, weight: .semibold))
            Text("Favorites keep your most used sites and apps close")
                .font(.system(size: 12))
                .foregroundStyle(theme.foreground.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 150)
        }
        .foregroundStyle(theme.foreground)
        .frame(maxWidth: .infinity)
        .frame(height: 94)
        .background(theme.modalButtonFill.opacity(0.28), in: shape)
        .overlay {
            shape.strokeBorder(theme.folderBackFill.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        }
        .overlay(alignment: .topTrailing) {
            if let dismiss {
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.foreground.opacity(0.7))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
                .accessibilityIdentifier("sidebarFavoritesEmptyStateDismissButton")
                .padding(2)
            }
        }
        .opacity(isTargeted ? 0.35 : 1)
    }
}
