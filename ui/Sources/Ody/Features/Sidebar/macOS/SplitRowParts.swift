import OdyIdentity
import SwiftUI

struct SplitPaneChip: View {
    let chrome: any SidebarRowChrome
    let content: ContentID
    let title: String
    let isSelected: Bool
    let showsClose: Bool
    var close: () -> Void = {}
    @State private var width: CGFloat = 0
    @Environment(\.theme) private var theme

    var body: some View {
        let card = RoundedRectangle(cornerRadius: 8, style: .continuous)
        HStack(spacing: 0) {
            chrome.favicon(of: content)
                .frame(width: 18, height: 18)
                .padding(.leading, 3.5)
            if width >= (showsClose ? 78 : 52) {
                Text(title)
                    .font(.system(size: 14))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.leading, 10)
            }
            if showsClose {
                Spacer(minLength: 0)
                SidebarCellButton(glyph: .close, action: close)
                    .odyToolTip("Archive this item", delay: OdyToolTipConfiguration.controlDelay, priority: 1)
                    .padding(.trailing, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 28)
        .onGeometryChange(for: CGFloat.self) {
            $0.size.width
        } action: {
            width = $0
        }
        .background { if isSelected { card.fill(theme.isDark ? .white.opacity(0.07) : .black.opacity(0.08)) } }
        .contentShape(card)
        .odyToolTip(title, delay: OdyToolTipConfiguration.rowDelay, priority: 0)
    }
}

struct SplitCombinePreview: View {
    let chrome: any SidebarRowChrome
    let content: ContentID
    let title: String
    let held: Int
    let last: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let lit = RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.selectedCard).frame(height: 28)
        HStack(spacing: 8.5) {
            if !last { ForEach(0..<held, id: \.self) { _ in lit } }
            SplitPaneChip(chrome: chrome, content: content, title: title, isSelected: false, showsClose: false)
            if last { ForEach(0..<held, id: \.self) { _ in lit } }
        }
        .padding(.leading, 4)
        .padding(.trailing, 34)
        .frame(height: 36)
        .background(card.fill(theme.itemFill))
        .overlay(alignment: .trailing) {
            CellGlyph(glyph: .close).frame(width: 24, height: 24).padding(.trailing, 7.5)
        }
        .padding(.horizontal, 1.5)
        .allowsHitTesting(false)
    }
}
