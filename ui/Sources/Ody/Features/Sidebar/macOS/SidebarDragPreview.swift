import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SidebarDragPreview: View, Animatable {
    let chrome: any SidebarRowChrome
    let drag: SidebarDrag
    let item: ItemID
    let space: SpaceID
    var morph: CGFloat
    var card: CGFloat = 0
    var depth: CGFloat = 0
    var count: Int?
    @Environment(\.theme) private var theme

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(morph, card) }
        set {
            morph = newValue.first
            card = newValue.second
        }
    }

    private var sidebar: WindowSidebar { drag.sidebar }

    var body: some View {
        let t = min(max(morph, 0), 1)
        let c = min(max(card, 0), 1)
        let baseWidth = drag.rowSize.width + (drag.tileSize.width - drag.rowSize.width) * t
        let baseHeight = drag.rowSize.height + (drag.tileSize.height - drag.rowSize.height) * t
        let baseAnchor = CGPoint(
            x: drag.rowAnchor.x + (drag.tileAnchor.x - drag.rowAnchor.x) * t,
            y: drag.rowAnchor.y + (drag.tileAnchor.y - drag.rowAnchor.y) * t)
        let cardAnchor = CGPoint(
            x: baseAnchor.x / max(baseWidth, 1) * drag.cardSize.width,
            y: baseAnchor.y / max(baseHeight, 1) * drag.cardSize.height)
        let width = baseWidth + (drag.cardSize.width - baseWidth) * c
        let height = baseHeight + (drag.cardSize.height - baseHeight) * c
        let anchor = CGPoint(
            x: baseAnchor.x + (cardAnchor.x - baseAnchor.x) * c, y: baseAnchor.y + (cardAnchor.y - baseAnchor.y) * c)
        let shape = RoundedRectangle(cornerRadius: 12 + 8 * c, style: .continuous)
        let fill = 1 - c * c * c
        let contents = drag.contents[item] ?? []
        let plain = contents.count == 1 ? contents.first.flatMap { sidebar.tab($0, in: space) } : nil
        let split = contents.count > 1 ? item.tab.flatMap { sidebar.split($0, in: space) } : nil
        ZStack(alignment: .topLeading) {
            if let plain {
                if let favicon = chrome.siteImage(of: plain.content) {
                    AppTrayRing(favicon: favicon, tileWidth: width).opacity(t)
                }
                title(plain.title, at: 36, height: height, t: t)
                glyph(width: width, height: height, t: t)
                chrome.favicon(of: plain.content)
                    .frame(width: 16, height: 16)
                    .offset(x: 10 + (width / 2 - 18) * t, y: (height - 16) / 2)
            } else if let split {
                SidebarDragSplit(
                    chrome: chrome, drag: drag, row: split, width: width, height: height, t: t,
                    title: { title($0, at: 39, height: height, t: t) },
                    glyph: { glyph(width: width, height: height, t: t) })
            } else if let folder = item.folder.flatMap({ sidebar.folder($0, in: space) }) {
                FolderIcon(state: .collapsed, customIcon: folder.icon, theme: theme)
                    .frame(width: FolderIcon.size.width, height: FolderIcon.size.height)
                    .frame(width: 24, height: 24)
                    .offset(x: 6, y: (height - 24) / 2)
                Text(folder.displayTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.foreground)
                    .lineLimit(1)
                    .frame(width: max(drag.rowSize.width - 46, 1), height: height, alignment: .leading)
                    .offset(x: 36)
            }
        }
        .opacity(1 - c)
        .frame(width: width, height: height, alignment: .topLeading)
        .background {
            shape.fill(theme.selectedCard).opacity((1 - t) * fill)
            shape.fill(theme.selectedTile).opacity(t * fill)
        }
        .overlay { if c > 0, let plain { pageCard(plain).opacity(c) } }
        .clipShape(shape)
        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .opacity(split != nil ? 0.9 : 0.7 + 0.3 * c)
        .overlay(alignment: .topLeading) {
            if let count {
                Text("\(count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 18, minHeight: 18)
                    .background(Capsule().fill(Color(nsColor: .systemRed)))
                    .offset(x: -6, y: -9)
            }
        }
        .offset(x: drag.location.x - anchor.x + depth * 6, y: drag.location.y - anchor.y + depth * 6)
    }

    private func pageCard(_ row: TabRowState) -> some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.opacity(0.9)
                chrome.favicon(of: row.content)
                    .frame(width: 16, height: 16)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)
                Text(row.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.horizontal, 8)
                    .frame(width: geometry.size.width)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.56)
            }
        }
    }

    private func title(_ text: String, at x: CGFloat, height: CGFloat, t: CGFloat) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(theme.foreground)
            .lineLimit(1)
            .frame(width: max(drag.rowSize.width - x - 40, 1), height: height, alignment: .leading)
            .offset(x: x)
            .opacity(max(0, 1 - t * 4))
    }

    private func glyph(width: CGFloat, height: CGFloat, t: CGFloat) -> some View {
        CellGlyph(glyph: drag.glyph)
            .frame(width: 24, height: 24)
            .offset(x: width - 30, y: (height - 24) / 2)
            .opacity(max(0, 1 - t * 4))
    }
}

private struct SidebarDragSplit<Title: View, Glyph: View>: View {
    let chrome: any SidebarRowChrome
    let drag: SidebarDrag
    let row: SplitRowState
    let width: CGFloat
    let height: CGFloat
    let t: CGFloat
    let title: (String) -> Title
    let glyph: () -> Glyph
    @Environment(\.theme) private var theme

    var body: some View {
        let panes = row.panes
        SplitAppTrayRing(favicons: panes.map { chrome.siteImage(of: $0.content) }, tileWidth: width).opacity(t)
        if row.isNamed {
            Group {
                if let icon = row.icon {
                    SpaceIconGlyph(icon: icon)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.secondaryGlyph)
                } else {
                    chrome.splitBadge(count: panes.count)
                }
            }
            .frame(width: 24, height: 24)
            .offset(x: 8.5, y: (height - 24) / 2)
            .opacity(max(0, 1 - t * 4))
            title(row.name)
            glyph()
        } else {
            let count = CGFloat(panes.count)
            let cell = (drag.rowSize.width - 8 - 8.5 * (count - 1)) / count
            let parts = SplitTileLayout.parts(panes.count, in: drag.tileSize)
            ForEach(Array(panes.enumerated()), id: \.element.id) { index, pane in
                let size = 16 - 4 * t
                let rowX = 4 + CGFloat(index) * (cell + 8.5)
                let tileX = parts[index].midX - size / 2
                let rowY = (drag.rowSize.height - size) / 2
                let tileY = parts[index].midY - size / 2
                Group {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(theme.isDark ? .white.opacity(0.07) : .black.opacity(0.08))
                        .frame(width: cell, height: 28)
                        .offset(x: rowX, y: (height - 28) / 2)
                    CellGlyph(glyph: .close)
                        .frame(width: 24, height: 24)
                        .offset(x: rowX + cell - 26, y: (height - 24) / 2)
                }
                .opacity(max(0, 1 - t * 4))
                chrome.favicon(of: pane.content)
                    .scaleEffect(size / 16)
                    .frame(width: size, height: size)
                    .offset(x: rowX + 4.5 + (tileX - rowX - 4.5) * t, y: rowY + (tileY - rowY) * t)
            }
        }
    }
}
