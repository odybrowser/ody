import SwiftUI

struct TabFavicon: View {
    let model: WindowModel
    let tab: SidebarTab
    @Environment(\.theme) private var theme

    var body: some View {
        if let icon = tab.icon {
            SpaceIconGlyph(icon: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.secondaryGlyph)
        } else if let icon = model.favicon(for: tab) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RoundedRectangle(cornerRadius: 3)
                .fill(theme.maxContrast.opacity(0.28))
                .frame(width: 14, height: 14)
        }
    }
}
