import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SwitcherView: View {
    static let shadowInsets = EdgeInsets(top: 120, leading: 144, bottom: 168, trailing: 144)
    static let height: CGFloat = 190
    private static let padding: CGFloat = 16
    private static let itemWidth: CGFloat = 181.75

    static func width(itemCount: Int) -> CGFloat { 2 * padding + itemWidth * CGFloat(itemCount) }

    let controller: SwitcherController
    let cards: any SwitcherCards
    let hover: (ContentID) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        HStack(spacing: 0) {
            ForEach(controller.switcher?.shown ?? [], id: \.self) { id in
                SwitcherCardView(cards: cards, content: id, focused: id == controller.switcher?.focused)
                    .frame(width: Self.itemWidth)
                    .onContinuousHover { if case .active = $0 { hover(id) } }
                    .onTapGesture { controller.dismiss(selecting: id) }
            }
        }
        .padding(Self.padding)
        .frame(height: Self.height)
        .background(Color(white: scheme == .dark ? 0.106 : 0.976), in: shape)
        .overlay {
            if scheme == .dark { shape.inset(by: 0.5).strokeBorder(Color(white: 0.31), lineWidth: 1) }
        }
        .overlay { shape.strokeBorder(scheme == .dark ? .black : Color(white: 0.643), lineWidth: 0.5) }
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 48, y: 24)
        .padding(Self.shadowInsets)
    }
}

private struct SwitcherCardView: View {
    let cards: any SwitcherCards
    let content: ContentID
    let focused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let card = cards.card(for: content) { layout(card) }
    }

    private func layout(_ card: SwitcherCard) -> some View {
        let panes = card.panes
        let peek = card.peek
        return VStack(spacing: 12) {
            Group {
                if panes.count > 1 {
                    let layout =
                        card.isVertical ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
                    layout {
                        ForEach(panes) { pane in
                            picture(pane.picture)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                    .padding(2)
                    .background(scheme == .dark ? Color(white: 0.11) : .white)
                } else {
                    picture(panes.first?.picture)
                }
            }
            .overlay { if peek != nil { Color.black.opacity(0.5) } }
            .frame(height: 105)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                if peek != nil {
                    picture(peek?.picture)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 0.5)
                        .padding(12)
                }
            }
            .shadow(color: .black.opacity(0.06), radius: 1, y: 2)
            .shadow(color: .black.opacity(0.25), radius: 8, y: 2.5)
            HStack(spacing: 8) {
                if panes.count > 1 {
                    ForEach(panes) { $0.icon.frame(maxWidth: .infinity) }
                } else {
                    panes.first?.icon
                    Text(card.title)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(scheme == .dark ? .white : focused ? .black : Color(white: 0.29))
                    Spacer(minLength: 0)
                }
                if let icon = peek?.icon {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
            .padding(.horizontal, 2)
        }
        .padding(12)
        .background {
            if focused { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(selectionFill) }
        }
        .contentShape(Rectangle())
    }

    private func picture(_ snapshot: NSImage?) -> some View {
        Color(white: scheme == .dark ? 0.11 : 0.973)
            .overlay(alignment: .top) {
                if let snapshot { Image(nsImage: snapshot).resizable().interpolation(.high).scaledToFill() }
            }
    }

    private var selectionFill: Color {
        let palette = cards.theme.semanticColorPalette[scheme]
        return scheme == .dark ? palette.hover.color : palette.focus.opacity(0.5).color
    }
}
