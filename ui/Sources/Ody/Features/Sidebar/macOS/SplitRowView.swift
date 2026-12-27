import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct SplitRowView: View {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let tab: TabID
    let space: SpaceID
    var depth = 0
    @State private var hovering = false
    @State private var renaming = false
    @State private var pressed = false
    @State private var capsules: [ContentID: CGRect] = [:]
    @State private var pickingIcon = false
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    var body: some View {
        if let row = sidebar.split(tab, in: space) { body(of: row) }
    }

    @ViewBuilder
    private func body(of row: SplitRowState) -> some View {
        let item = ItemID.tab(tab)
        let indent = CGFloat(depth) * 16
        let selected = row.isSelected
        let pinned = row.isPinned
        let named = renaming || row.isNamed
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(spacing: 0) {
            if named {
                Group {
                    if let icon = row.icon {
                        SpaceIconGlyph(icon: icon)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(theme.secondaryGlyph)
                    } else {
                        chrome.splitBadge(count: row.panes.count)
                    }
                }
                .frame(width: 24, height: 24)
                Group {
                    if renaming {
                        InlineRenameField(layout: layout, text: row.name) { value in
                            sidebar.perform(.renameSplit(tab, to: value))
                            renaming = false
                        } onCancel: { _ in
                            renaming = false
                        }
                        .frame(height: 19)
                    } else {
                        Text(row.name).lineLimit(1).truncationMode(.tail)
                    }
                }
                .font(.system(size: 14))
                .foregroundStyle(theme.foreground)
                .padding(.leading, 6)
                Spacer(minLength: 0)
            } else {
                ForEach(Array(row.panes.enumerated()), id: \.element.id) { index, pane in
                    if index > 0 {
                        theme.separator.frame(width: 0.5, height: 16).frame(width: 8.5).opacity(selected ? 0 : 1)
                    }
                    SplitPaneChip(
                        chrome: chrome, content: pane.content, title: pane.title, isSelected: selected,
                        showsClose: selected && hovering && !pinned
                    ) { sidebar.perform(.close(pane.content)) }
                    .sidebarDragFrame { capsules[pane.content] = $0 }
                }
            }
        }
        .padding(.leading, named ? 4.5 : 4)
        .padding(.trailing, hovering && (!selected || pinned) ? 34 : 4)
        .frame(height: 36)
        .background {
            card.fill(
                selected
                    ? theme.selectedCard
                    : drag?.target?.placement.joined == item
                        ? theme.itemHoveredFill : hovering ? theme.itemFill : .clear
            )
            .shadow(color: selected ? theme.selectedShadow : .clear, radius: 1, y: 1)
        }
        .contentShape(card)
        .padding(.horizontal, 1.5)
        .padding(.leading, indent)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        if !selected {
                            sidebar.perform(.selectSplit(tab))
                        } else if let pane = capsules.first(where: { $0.value.contains(value.startLocation) })?.key {
                            sidebar.perform(.select(pane))
                        }
                    }
                    drag?.update(
                        SidebarGrab(lead: item, origin: pinned ? .pinned : .ordinary),
                        glyph: selected && pinned ? .minus : .close, at: value.location, start: value.startLocation,
                        layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    drag?.finish(layout: layout)
                },
            including: renaming ? .subviews : .all
        )
        .overlay(alignment: .trailing) {
            if hovering, !selected || pinned {
                SidebarCellButton(glyph: selected ? .minus : .close) {
                    sidebar.perform(selected ? .closeSplitPages(tab) : .closeSplit(tab))
                }
                .odyToolTip(
                    selected ? "Close this item" : "Archive this item",
                    shortcut: selected ? chrome.archiveShortcut : nil,
                    delay: OdyToolTipConfiguration.controlDelay,
                    priority: 1
                )
                .padding(.trailing, 7.5)
            }
        }
        .opacity(drag?.grab?.lead == item && drag?.settling == true ? 0 : 1)
        .popover(
            isPresented: $pickingIcon,
            attachmentAnchor: .rect(.rect(CGRect(x: 16 + indent, y: 2, width: 20, height: 36))), arrowEdge: .bottom
        ) {
            SpaceIconPicker(selection: row.icon) { sidebar.perform(.setSplitIcon(tab, to: $0)) }
        }
        .frame(height: 40)
        .onPagedHover { hovering = $0 }
        .sidebarDragFrame { drag?.rows[item] = SidebarDrag.RowFrame(rect: $0, space: space) }
        .onDisappear { drag?.rows[item] = nil }
        .onChange(of: row.wantsRename, initial: true) { _, wants in
            guard wants else { return }
            sidebar.perform(.tookRename(.tab(tab)))
            renaming = true
        }
        .sidebarMenuExclusion()
        .contextMenu {
            SplitRowMenu(
                sidebar: sidebar, row: row, changeIcon: { Task { pickingIcon = true } }, rename: { renaming = true })
        }
    }
}
