import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

struct CommandBarView: View {
    enum Presentation {
        case window, littleWindow, littleBar

        @MainActor var width: CGFloat { self == .window ? CommandBarView.width : LittleBrowserFrame.barSize.width }
    }

    static let width: CGFloat = 766
    static let rowHeight: CGFloat = 50
    static let visibleRows = 5
    static let topAboveMiddle: CGFloat = 169.5
    private static let anchoredWidths: ClosedRange<CGFloat> = 350...720
    private static let anchoredFont = NSFont.systemFont(ofSize: 13, weight: .medium)

    let controller: CommandBarController
    let surroundings: CommandBarSurroundings
    let bar: CommandBar
    let themeFocus: Color
    var presentation = Presentation.window
    var sidebarWidth: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme
    @State private var bounces = 0.0
    @State private var glow: (id: UUID, color: Color)?

    var body: some View {
        let rows = bar.rows
        let tabs = controller.source.tabs
        GeometryReader { geometry in
            let fills = presentation == .littleBar
            let anchor = anchor(in: geometry)
            ZStack(alignment: anchor == nil ? .top : .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { controller.close() }
                    .padding(.leading, sidebarWidth)
                if let anchor {
                    card(rows, anchoredHeight: geometry.size.height - anchor.top)
                        .background { if let glow { SiteSearchGlow(color: glow.color).id(glow.id) } }
                        .modifier(CommandBarBounce(count: bounces))
                        .frame(width: anchor.width)
                        .padding(.top, anchor.top)
                        .padding(.leading, anchor.left)
                } else {
                    card(rows)
                        .background { if let glow { SiteSearchGlow(color: glow.color).id(glow.id) } }
                        .modifier(CommandBarBounce(count: fills ? 0 : bounces))
                        .frame(width: fills ? geometry.size.width : min(presentation.width, geometry.size.width - 32))
                        .padding(.top, fills ? 0 : max(geometry.size.height / 2 - Self.topAboveMiddle, 0))
                }
            }
        }
        .onChange(of: bar.scope != nil) { _, _ in
            withAnimation(.linear(duration: CommandBarBounce.duration)) { bounces += 1 }
        }
        .onChange(of: bar.scopeColor) { _, color in
            if let color { glow = (UUID(), Color(nsColor: color.color)) }
        }
        .task(id: glow?.id) {
            try? await Task.sleep(for: .seconds(SiteSearchGlow.duration))
            if !Task.isCancelled { glow = nil }
        }
        .onChange(of: bar.autocomplete.input) { _, _ in bar.answersArrived() }
        .onChange(of: bar.autocomplete.matches) { _, _ in bar.answersArrived() }
        .onChange(of: bar.autocomplete.additionalMatches) { _, _ in bar.answersArrived() }
        .onChange(of: tabs) { _, _ in bar.answersArrived() }
        .onChange(of: controller.source.currentPage) { _, _ in bar.answersArrived() }
    }

    private func anchor(in geometry: GeometryProxy) -> (left: CGFloat, top: CGFloat, width: CGFloat)? {
        guard presentation == .window, let field = bar.anchor else { return nil }
        let origin = geometry.frame(in: .global).origin
        let left = field.minX - origin.x
        let text = (bar.field.string as NSString).size(withAttributes: [.font: Self.anchoredFont]).width.rounded(.up)
        let width = min(
            max(field.width, Self.anchoredWidths.lowerBound, text + 3 + 110), Self.anchoredWidths.upperBound,
            max(geometry.size.width - 80 - left, field.width))
        return (left, field.minY - origin.y - 2, width)
    }

    private var scopeFocus: Color {
        guard let scope = bar.scopeColor else { return themeFocus }
        if scope.isFromTable { return Color(nsColor: scope.color) }
        let palette = WindowTheme.PrimaryColorPalette(key: scope.color)
        return WindowTheme.SemanticColorPalette(palette, colorScheme == .dark ? .dark : .light).focus.color
    }

    private func card(_ rows: [CommandBar.Row], anchoredHeight: CGFloat? = nil) -> some View {
        let isDark = colorScheme == .dark
        let anchored = anchoredHeight != nil
        return VStack(spacing: 0) {
            HStack(spacing: anchored ? 11 : 10) {
                if let scope = bar.scope {
                    Image(systemName: "magnifyingglass")
                        .frame(width: 18)
                    SiteSearchPill(name: scope.name, color: scopeFocus)
                        .padding(.leading, 3)
                        .padding(.trailing, 1.5)
                } else {
                    let chosen = rows.indices.contains(bar.selectedIndex) ? rows[bar.selectedIndex] : nil
                    if let chosen, chosen.isPage, let favicon = favicon(for: chosen) {
                        Image(nsImage: favicon).resizable().scaledToFit()
                            .frame(width: 16, height: 16)
                            .frame(width: 18)
                    } else {
                        Image(systemName: fieldIcon(chosen))
                            .frame(width: 18)
                    }
                }
                CommandBarField(
                    bar: bar, controller: controller, isUnderDialog: surroundings.isUnderDialog(), isDark: isDark,
                    font: anchored ? Self.anchoredFont : CommandBarField.font
                )
                .frame(height: anchored ? 18 : 24)
                if let hint = bar.siteSearchHint {
                    SiteSearchHint(name: hint.name) { bar.enterScope(hint) }
                }
                if presentation != .window {
                    Button {
                        controller.close()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .frame(width: 26, height: 26)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .opacity(0.5)
                    .accessibilityLabel("Close")
                }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isDark ? Color.white : .black)
            .padding(.leading, 23)
            .padding(.trailing, 16)
            .frame(height: anchored ? 50 : 64)
            if let anchoredHeight, !rows.isEmpty {
                list(rows, showsAddress: false, maxHeight: max(anchoredHeight - 50 - 10 - 24, Self.rowHeight))
                    .padding(.bottom, 10)
            } else if !rows.isEmpty {
                Rectangle()
                    .fill(CommandBarInk.color(isDark, 0.1, 0.1))
                    .frame(height: 0.5)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                list(rows)
                    .padding(.bottom, 9.5)
            }
        }
        .frame(maxHeight: presentation == .littleBar ? .infinity : nil, alignment: .top)
        .modifier(
            PopoverBackgroundView(
                cornerRadius: presentation == .littleBar ? 0 : 12,
                shadowColor: .black.opacity(presentation == .littleBar ? 0 : 0.5), shadowRadius: 48, shadowY: 24))
    }

    private func list(_ rows: [CommandBar.Row], showsAddress: Bool = true, maxHeight: CGFloat = .infinity)
        -> some View
    {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        CommandBarRowView(
                            row: row, icon: icon(for: row), favicon: favicon(for: row),
                            selected: index == bar.selectedIndex, focus: scopeFocus, showsAddress: showsAddress
                        )
                        .id(index)
                        .onTapGesture {
                            bar.select(index)
                            bar.submit(NSEvent.modifierFlags)
                        }
                    }
                }
                .padding(.horizontal, 10)
            }
            .frame(height: min(CGFloat(min(rows.count, Self.visibleRows)) * Self.rowHeight, maxHeight))
            .onChange(of: bar.selectedIndex) { _, index in proxy.scrollTo(index) }
        }
    }

    private func favicon(for row: CommandBar.Row) -> NSImage? {
        switch row.source {
        case .tab(let tab): surroundings.favicon(tab.content)
        case .page(let page) where page.isCurrent:
            surroundings.currentFavicon() ?? page.content.flatMap(surroundings.favicon)
        case .page(let page): page.content.flatMap(surroundings.favicon) ?? bar.favicon(forSiteAt: page.url)
        case .match, .command: nil
        }
    }

    private func fieldIcon(_ row: CommandBar.Row?) -> String {
        switch row?.source {
        case .tab, .command: "magnifyingglass"
        default: icon(for: row)
        }
    }

    private func icon(for row: CommandBar.Row?) -> String {
        switch row?.kind {
        case .historyURL, .historyTitle: "clock"
        case .searchWhatYouTyped, .searchHistory, .searchSuggest, .searchSuggestEntity, .searchOtherEngine:
            "magnifyingglass"
        case .urlWhatYouTyped, .navSuggest, nil: "globe"
        }
    }
}

enum CommandBarInk {
    static func color(_ isDark: Bool, _ light: Double, _ dark: Double) -> Color {
        isDark ? .white.opacity(dark) : .black.opacity(light)
    }
}
