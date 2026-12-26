import OdyApplication
import OdyDomain
import SwiftUI

struct FavoriteSplitTile: View {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let tab: TabID
    let space: SpaceID
    let width: CGFloat
    let isShown: Bool
    @State private var hovering = false
    @State private var pressed = false
    @State private var pickingIcon = false
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    var body: some View {
        if let row = sidebar.split(tab, in: space) { body(of: row) }
    }

    @ViewBuilder
    private func body(of row: SplitRowState) -> some View {
        let selected = isShown && row.isSelected
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let favicons = row.panes.map { chrome.siteImage(of: $0.content) }
        let size = CGSize(width: width, height: 47)
        ZStack {
            if let icon = row.icon {
                shape.fill(selected ? theme.selectedTile : hovering ? theme.itemHoveredFill : theme.itemFill)
                    .shadow(color: .black.opacity(selected ? 0.1 : 0), radius: 2, y: 1)
                SpaceIconGlyph(icon: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(theme.secondaryGlyph)
            } else if selected {
                shape.fill(theme.selectedTile).shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                SplitAppTrayVisualEffect(favicons: favicons, tileWidth: width)
                    .opacity(theme.isDark ? (hovering ? 0.3 : 0.2) : (hovering ? 0.1 : 0))
                SplitAppTrayRing(favicons: favicons, tileWidth: width)
            } else {
                shape.fill(hovering ? theme.itemHoveredFill : theme.itemFill)
                    .mask { FavoriteSplitGaps(count: row.panes.count, size: size) }
                    .animation(.easeOut(duration: hovering ? 0.14 : 0.1), value: hovering)
            }
            if row.icon == nil {
                let parts = SplitTileLayout.parts(row.panes.count, in: size)
                ForEach(Array(row.panes.enumerated()), id: \.element.id) { index, _ in
                    if let favicon = favicons[index] {
                        Image(nsImage: favicon)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 12, height: 12)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .position(x: parts[index].midX, y: parts[index].midY)
                    }
                }
            }
        }
        .frame(width: width, height: 47)
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        sidebar.perform(.selectSplit(tab))
                    }
                    chrome.grab(
                        SidebarRowGrab(
                            item: .tab(tab), isFavorite: true, location: value.location, start: value.startLocation),
                        with: drag, layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    chrome.drop(with: drag, layout: layout)
                }
        )
        .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
            SpaceIconPicker(selection: row.icon) { sidebar.perform(.setSplitIcon(tab, to: $0)) }
        }
        .onPagedHover { hovering = $0 }
        .sidebarDragFrame { drag?.tiles[tab.rawValue] = $0 }
        .contextMenu { FavoriteSplitMenu(sidebar: sidebar, row: row) { Task { pickingIcon = true } } }
    }
}

private struct FavoriteSplitGaps: View {
    let count: Int
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
            ForEach(Array(SplitTileLayout.gaps(count, in: size).enumerated()), id: \.offset) { _, gap in
                Rectangle().frame(width: gap.width, height: gap.height).offset(x: gap.minX, y: gap.minY)
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()
    }
}

private struct FavoriteSplitMenu: View {
    let sidebar: WindowSidebar
    let row: SplitRowState
    let changeIcon: () -> Void

    var body: some View {
        let tab = row.tab
        Button("Share Split View…") {}.disabled(true)
        Divider()
        Button("Separate All Tabs") { sidebar.perform(.separateAll(tab)) }
        Button("Add Tab…") {}.disabled(true)
        Button(row.isVertical ? "Convert to Horizontal Split View" : "Convert to Vertical Split View") {
            sidebar.perform(.flipOrientation(tab))
        }
        Section("Tab Options") {
            ForEach(row.panes) { pane in
                Menu(pane.title) {
                    Button("Separate from Split View") { sidebar.perform(.separate(pane.content)) }
                }
            }
        }
        Divider()
        if row.isNamed {
            Button("Reset Name and Icon") { sidebar.perform(.resetSplitNameAndIcon(tab)) }
        }
        Button("Change Icon…", action: changeIcon)
        Divider()
        Button("Duplicate") { sidebar.perform(.duplicateSplit(tab)) }
        Menu("Move to") {
            ForEach(row.destinations) { destination in
                Button(destination.name) { sidebar.perform(.moveSplit(tab, to: destination.space)) }
                    .disabled(!destination.isAllowed)
            }
            Divider()
            Button("New Space…") { sidebar.perform(.moveSplitToNewSpace(tab)) }
        }
        Divider()
        Button("Archive Item") { sidebar.perform(.closeSplit(tab)) }
    }
}
