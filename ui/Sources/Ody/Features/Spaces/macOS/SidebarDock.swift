import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI
import UniformTypeIdentifiers

struct SidebarDock: View {
    let features: WindowFeatures
    let layout: WindowLayoutController
    @State private var hovered: WindowLayoutPage?
    @Environment(\.sidebarDrag) private var drag

    @State private var creationIndex = 0

    var body: some View {
        let pages = layout.sidebarPages
        let page = layout.sidebarPage
        let creation = layout.dockSpaceCreationProgress
        let items = self.items
        let transition = layout.dockSelectionTransition(in: pages)
        let current =
            transition?.current
            ?? (pages.isEmpty ? nil : pages[Int(min(max(page.rounded(), 0), CGFloat(pages.count - 1)))])
        let wide = hovered == nil || hovered == current ? 1 : 2
        GeometryReader { geometry in
            let normal = Slots(width: geometry.size.width, count: items.count - 1, wide: wide)
            let open = Slots(width: geometry.size.width, count: items.count, wide: wide)
            let compact = (creation < 0.5 ? normal : open).compact
            let row = HStack(spacing: 0) {
                ForEach(items, id: \.self) { item in
                    let isHovered = hovered == item
                    let isCreation = item == .spaceCreation
                    let isWide = item == current || isHovered
                    let paged =
                        transition.map { $0.selection[item, default: 0] }
                        ?? pages.firstIndex(of: item).map { max(0, 1 - abs(page - CGFloat($0))) } ?? 0
                    let selection = compact && isHovered || isCreation ? 1 : min(paged, 1 - creation)
                    let width =
                        isCreation
                        ? open.width(isWide) * creation
                        : normal.width(isWide) + (open.width(isWide) - normal.width(isWide)) * creation
                    SidebarDockItem(
                        features: features, layout: layout, item: item, selection: selection, isHovered: isHovered,
                        compact: compact
                    )
                    .scaleEffect(isCreation ? 0.5 + 0.5 * creation : 1)
                    .opacity(isCreation ? creation : 1)
                    .frame(width: width, height: 32)
                    .sidebarDragFrame { if case .space(let id) = item { drag?.dockItems[SpaceID(id)] = $0 } }
                    .onDisappear { if case .space(let id) = item { drag?.dockItems[SpaceID(id)] = nil } }
                    .onHover { inside in hovered = inside ? item : hovered == item ? nil : hovered }
                }
            }
            if normal.total + (open.total - normal.total) * creation <= geometry.size.width {
                row.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) { row }
                        .onAppear { proxy.scrollTo(shownPage, anchor: .center) }
                        .onChange(of: geometry.size.width) {
                            proxy.scrollTo(shownPage, anchor: .center)
                        }
                        .onChange(of: features.spacePages.shownSpace) { _, id in
                            withAnimation(.easeOut(duration: 0.16)) {
                                proxy.scrollTo(WindowLayoutPage.space(id.rawValue), anchor: .center)
                            }
                        }
                }
            }
        }
        .frame(height: 32)
        .onChange(of: features.spaces.creationIndex) { _, index in
            if let index { creationIndex = index }
        }
    }

    private var shownPage: WindowLayoutPage { .space(features.spacePages.shownSpace.rawValue) }

    private var items: [WindowLayoutPage] {
        var items = features.spacePages.spaces.map { WindowLayoutPage.space($0.id.rawValue) }
        items.insert(.spaceCreation, at: min(features.spaces.creationIndex ?? creationIndex, items.count))
        return items
    }

    private struct Slots {
        let unit: CGFloat
        let other: CGFloat
        let compact: Bool
        let total: CGFloat

        init(width: CGFloat, count: Int, wide: Int) {
            let n = CGFloat(max(count, 1))
            let wide = CGFloat(min(wide, count))
            unit = min(max(width / n, 8), 34)
            compact = unit < 22
            other = n > wide ? max((width - 22 * wide) / (n - wide), 8) : 22
            total = compact ? 22 * wide + other * (n - wide) : unit * n
        }

        func width(_ wide: Bool) -> CGFloat { compact ? (wide ? 22 : other) : unit }
    }
}

private struct SidebarDockItem: View {
    let features: WindowFeatures
    let layout: WindowLayoutController
    let item: WindowLayoutPage
    let selection: CGFloat
    let isHovered: Bool
    let compact: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        switch item {
        case .space(let id):
            if let space = features.spaces.space(SpaceID(id)) {
                Button {
                    features.spacePages.select(space.id)
                } label: {
                    content(icon: space.icon, tint: tint(space))
                }
                .buttonStyle(PressStyle())
                .odyToolTip(space.name)
                .accessibilityLabel(space.name)
                .spaceContextMenu(isEnabled: !features.spacePages.coversWindow) {
                    SpaceMenu(features: features, layout: layout, space: space)
                }
            }
        case .spaceCreation:
            content(icon: nil, tint: theme.dockInk).accessibilityLabel("New Space")
        case .home:
            EmptyView()
        }
    }

    private func content(icon: String?, tint: Color) -> some View {
        let rest = theme.dockRestAlpha
        let highlight = isHovered ? 0.7 : rest
        return ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(theme.dockHoverFill)
                .opacity(isHovered && !compact ? 1 : 0)
            if compact && selection <= 0 && !isHovered {
                Circle().fill(theme.dockInk).frame(width: 4, height: 4).opacity(rest)
            } else if let icon {
                let active = (isHovered ? 0.7 : 0) + selection * (1 - (isHovered ? 0.7 : 0))
                ZStack {
                    SpaceIconGlyph(icon: icon)
                        .foregroundStyle(theme.dockInk)
                        .modifier(RestingEmoji(isEmoji: !icon.allSatisfy(\.isASCII), isDark: theme.isDark))
                        .opacity((isHovered ? 0 : rest) * (1 - selection))
                    SpaceIconGlyph(icon: icon).foregroundStyle(tint).opacity(active)
                }
                .font(.system(size: 13, weight: .semibold))
            } else {
                Circle().fill(theme.dockInk).frame(width: 8, height: 8).opacity(highlight + selection * (1 - highlight))
            }
        }
        .contentShape(Rectangle())
        .animation(.easeInOut(duration: 0.25), value: isHovered)
    }

    private func tint(_ space: SpaceEntry) -> Color {
        guard let windowTheme = features.spaces.customTheme(of: space.id) else { return theme.dockInk }
        return windowTheme.semanticColorPalette[theme.isDark ? .dark : .light].maxContrastColor.color
    }

    private struct PressStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.95 : 1)
                .animation(.timingCurve(0.215, 0.61, 0.355, 1, duration: 0.13), value: configuration.isPressed)
        }
    }

    private struct RestingEmoji: ViewModifier {
        let isEmoji: Bool
        let isDark: Bool

        func body(content: Self.Content) -> some View {
            if isEmoji {
                content.grayscale(1).colorMultiply(Color(white: isDark ? 0.8 : 0.5))
            } else {
                content
            }
        }
    }
}
