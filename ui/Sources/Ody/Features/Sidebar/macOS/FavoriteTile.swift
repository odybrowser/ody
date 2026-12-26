import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct FavoriteTile: View {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let content: ContentID
    let space: SpaceID
    let width: CGFloat
    let isShown: Bool
    @State private var hovering = false
    @State private var pressed = false
    @State private var pickingIcon = false
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    var body: some View {
        if let row = sidebar.tab(content, in: space) { body(of: row) }
    }

    private func press() {
        let event = NSApp.currentEvent
        let down = event?.type == .leftMouseDown
        let flags = (down ? event?.modifierFlags ?? [] : NSEvent.modifierFlags)
            .intersection([.command, .shift, .option, .control])
        if flags == .command, !down || event?.clickCount == 1 {
            sidebar.perform(.separatePage(content))
        } else {
            sidebar.perform(.select(content))
        }
    }

    @ViewBuilder
    private func body(of row: TabRowState) -> some View {
        let selected = isShown && row.isCurrent
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let favicon = chrome.tileImage(of: content)
        ZStack {
            shape.fill(selected ? theme.selectedTile : .clear)
                .shadow(color: .black.opacity(selected ? 0.1 : 0), radius: 2, y: 1)
            if let favicon, selected {
                AppTrayVisualEffect(favicon: favicon, tileWidth: width)
                    .opacity(theme.isDark ? (hovering ? 0.3 : 0.2) : (hovering ? 0.1 : 0))
                    .animation(.easeOut(duration: 0.12), value: hovering)
                AppTrayRing(favicon: favicon, tileWidth: width)
            }
            shape.fill(selected ? .clear : hovering ? theme.itemHoveredFill : theme.itemFill)
                .animation(.easeOut(duration: hovering ? 0.14 : 0.1), value: hovering)
            if let favicon {
                Image(nsImage: favicon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
        }
        .frame(width: width, height: 47)
        .overlay(alignment: .topTrailing) {
            if row.hasPeek { FavoritePeekBadge(favicon: chrome.peekFavicon(of: content)) }
        }
        .overlay { chrome.unreadBadge(of: content, shown: isShown) }
        .overlay(alignment: .topLeading) {
            if row.isRecording { RecordingDot().padding(6) }
        }
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        press()
                    }
                    chrome.grab(
                        SidebarRowGrab(
                            item: .tab(TabID(content.rawValue)), isFavorite: true, location: value.location,
                            start: value.startLocation),
                        with: drag, layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    chrome.drop(with: drag, layout: layout)
                }
        )
        .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
            SpaceIconPicker(selection: row.icon) { sidebar.perform(.setTabIcon(content, to: $0)) }
        }
        .onPagedHover { hovering = $0 }
        .tabPreviewAnchor(
            chrome: chrome, layout: layout, content: content, hovering: hovering,
            eligible: isShown && !pressed && !pickingIcon
        )
        .sidebarDragFrame { if isShown { drag?.tiles[content.rawValue] = $0 } }
        .platformContextMenu(isEnabled: row.allowsMenu) {
            chrome.tabMenu(for: content, changeIcon: { Task { pickingIcon = true } }, rename: {})
        }
    }
}

private struct FavoritePeekBadge: View {
    let favicon: NSImage?
    @Environment(\.theme) private var theme

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(theme.isDark ? Color.black : .white)
            .frame(width: 20, height: 20)
            .shadow(color: .black.opacity(0.25), radius: 4, y: 1.5)
            .overlay {
                if let favicon {
                    Image(nsImage: favicon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 16, height: 16)
                }
            }
            .offset(x: 4, y: -4)
    }
}
