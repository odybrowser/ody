import SwiftUI

/// Arc's `updateSummary` banner after an update, without its Gift row. Sizes are read off a screenshot of Arc's
/// card; the row's hover fill and the icon's colour are Ody's own.
struct UpdateSummaryBanner: View {
    let state: SidebarBanner.UpdateSummaryState
    let primaryAction: () -> Void
    let dismissAction: () -> Void
    @State private var isRowHovered = false
    @Environment(\.theme) private var theme

    var body: some View {
        SidebarBannerCard(
            title: state.title, narrowTitle: state.narrowTitle, expandedHeight: 57, identifier: "updateSummaryBanner",
            dismissAction: dismissAction
        ) {
            Button(action: primaryAction) {
                HStack(spacing: 6) {
                    Image(systemName: "heart.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(theme.modalButtonGlyph)
                    Text(state.actionTitle)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(theme.isDark ? Color.white : .black)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 6)
                .frame(height: 24)
                .background(isRowHovered ? theme.itemFill : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isRowHovered = $0 }
            .padding(4)
        }
    }
}
