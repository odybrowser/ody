import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SidebarSpacePage: View {
    private enum Item: Identifiable {
        static let dividerID = UUID()
        static let newTabID = UUID()

        case row(SidebarOutline.Row)
        case divider
        case newTab

        var id: UUID {
            switch self {
            case .row(let row): row.item.tab?.rawValue ?? row.item.folder?.rawValue ?? UUID()
            case .divider: Self.dividerID
            case .newTab: Self.newTabID
            }
        }
    }

    let features: WindowFeatures
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let space: SpaceEntry
    let hidesScrollIndicators: Bool
    let showsDownloads: Bool
    @State private var canScrollDown = false
    @Environment(\.sidebarDrag) private var drag
    @Environment(\.sidebarRevealsControls) private var revealed

    var body: some View {
        let pages = features.spacePages
        let shown = space.id
        let outline = sidebar.outline(of: shown)
        let unpinned = (outline?.ordinary ?? []).map(Item.row)
        let collapsed = outline?.isPinnedCollapsed == true
        let pinned = (outline?.pinned ?? []).map(Item.row)
        let pinnedIDs = Set(pinned.map(\.id))
        let global = pages.kind == .main
        let items = pinned + (unpinned.isEmpty || !global ? [] : [.divider]) + [.newTab] + unpinned
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 1) {
                    if global {
                        SpaceNameRow(features: features, layout: layout, space: space, outline: outline)
                            .sidebarDragFrame { drag?.lists[shown, default: .init()].header = $0 }
                    } else {
                        ProfileIndicatorView(features: features, space: space)
                    }
                    ForEach(items) { item in
                        switch item {
                        case .row(let row):
                            switch (row.kind, row.item) {
                            case (.tab(let content), _):
                                TabRow(
                                    sidebar: sidebar, chrome: chrome, layout: layout, item: row.item,
                                    content: content, space: shown, depth: row.depth
                                )
                                .transition(
                                    pinnedIDs.contains(content.rawValue)
                                        ? .asymmetric(
                                            insertion: .opacity.animation(.easeOut(duration: 0.08)),
                                            removal: .identity)
                                        : .opacity)
                            case (.folder(let isExpanded, let isPeeked), .folder(let folder)):
                                FolderRowView(
                                    sidebar: sidebar, chrome: chrome, layout: layout, folder: folder, space: shown,
                                    depth: row.depth, isExpanded: isExpanded, isPeeked: isPeeked
                                )
                                .transition(
                                    .asymmetric(
                                        insertion: .opacity.animation(.easeOut(duration: 0.08)), removal: .identity))
                            case (.split, .tab(let tab)):
                                SplitRowView(
                                    sidebar: sidebar, chrome: chrome, layout: layout, tab: tab, space: shown,
                                    depth: row.depth
                                )
                                .transition(.opacity)
                            default:
                                EmptyView()
                            }
                        case .divider:
                            ClearDivider(features: features, space: space.id, showsClear: revealed)
                                .sidebarDragFrame { drag?.lists[shown, default: .init()].divider = $0 }
                                .onDisappear { drag?.lists[shown]?.divider = nil }
                        case .newTab:
                            NewTabRow(commandBar: features.commandBar, isCurrent: space.id == pages.shownSpace)
                                .sidebarDragFrame { drag?.lists[shown, default: .init()].newTab = $0 }
                        }
                    }
                }
                .padding([.horizontal, .bottom], 8)
                .id(space.id.rawValue)
                .onGeometryChange(for: Bool.self) { geometry in
                    guard let viewport = geometry.bounds(of: .scrollView(axis: .vertical)) else { return false }
                    return geometry.size.height > viewport.maxY + 1
                } action: {
                    canScrollDown = $0
                }
                .animation(
                    collapsed
                        ? .spring(response: 0.125, dampingFraction: 0.94)
                        : .spring(response: 0.135, dampingFraction: 0.9),
                    value: collapsed
                )
                .animation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.12), value: items.map(\.id))
                .background { SpaceScroller(hidesWhilePaging: hidesScrollIndicators) }
            }
            .onChange(of: pages.editingFolder) { _, id in
                guard let id, space.id == pages.shownSpace else { return }
                withAnimation(.easeOut(duration: 0.16)) { proxy.scrollTo(id, anchor: .center) }
            }
            .onChange(of: pages.reveals) {
                guard let id = pages.revealedRow, space.id == pages.shownSpace else { return }
                withAnimation(.easeOut(duration: 0.16)) { proxy.scrollTo(id) }
            }
            .overlay(alignment: .bottom) {
                if canScrollDown, !showsDownloads, !hidesScrollIndicators {
                    ScrollToBottomButton {
                        proxy.scrollTo(space.id.rawValue, anchor: .bottom)
                    }
                    .padding(.bottom, 8)
                }
            }
        }
        .spaceContextMenu(
            isEnabled: global && space.id == pages.shownSpace && !pages.showsLibrary && !pages.coversWindow
        ) {
            SpaceMenu(features: features, layout: layout, space: space)
        }
        .sidebarDragFrame { drag?.lists[shown, default: .init()].area = $0 }
    }
}

private struct ScrollToBottomButton: View {
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2), action)
        } label: {
            Image(systemName: "arrow.down")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.black)
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.94), in: Circle())
                .shadow(color: .black.opacity(0.14), radius: 3, y: 1)
                .scaleEffect(hovering ? 30.0 / 28 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.36), value: hovering)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("Scroll to Bottom")
        .odyToolTip("Scroll to Bottom")
    }
}
