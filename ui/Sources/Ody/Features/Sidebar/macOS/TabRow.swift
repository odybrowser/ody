import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

struct TabRow: View {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let content: ContentID
    let space: SpaceID
    var depth = 0
    var place = SidebarRowPlace.sidebar
    @State private var hovering = false
    @State private var size = CGSize.zero
    @State private var pressed = false
    @State private var previous: ContentID?
    @State private var bounces = 0
    @State private var renaming = false
    @State private var renameEndingClick: TimeInterval?
    @State private var clickRenames = false
    @State private var pickingIcon = false
    @State private var picking = false
    @State private var heldMembers: [ItemID] = []
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    private var item: ItemID { .tab(TabID(content.rawValue)) }

    var body: some View {
        if let row = sidebar.tab(content, in: space) { body(of: row) }
    }

    @ViewBuilder
    private func body(of row: TabRowState) -> some View {
        let id = content.rawValue
        let inCard = place == .card
        let indent = CGFloat(depth) * 16
        let selected = !inCard && row.isSelected
        let current = !inCard && row.isCurrent
        let multiSelected = !inCard && row.isMultiSelected
        let glyph: SidebarCellButton.Glyph = !inCard && row.closeControl == .keepsPinned ? .minus : .close
        let dragged = !inCard && drag?.entry?.id == id
        let combining = !inCard && drag?.target?.combine == id
        let showsButton = hovering && !dragged && !combining
        let showsShareButton = showsButton && !row.hasPeek && !inCard && row.canShare
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(spacing: 0) {
            TabRowLabel(
                row: row, chrome: chrome, showsSavedTitle: inCard, isRenaming: renaming,
                toggleMute: { sidebar.perform(.toggleMute(content)) }
            ) { renameField(row) }
        }
        .padding(.leading, 6)
        .padding(.trailing, showsShareButton ? 55 : showsButton || row.hasPeek ? 31 : 10)
        .frame(height: 36)
        .background {
            card.fill(
                selected
                    ? theme.selectedCard : multiSelected ? theme.multiSelectedCard : hovering ? theme.itemFill : .clear
            )
            .shadow(color: selected ? theme.selectedShadow : .clear, radius: 1, y: 1)
        }
        .overlay {
            if !inCard, let highlight = row.highlight { TabHighlightRing(isDeveloper: highlight == .developer) }
        }
        .opacity(combining ? 0 : 1)
        .overlay {
            if combining, let drag {
                let held = drag.memberIDs.isEmpty ? 1 : chrome.combinedCount(drag.memberIDs, onto: content)
                SplitCombinePreview(
                    chrome: chrome, content: content, title: row.title, held: held,
                    last: drag.target?.combinesLast == true)
            }
        }
        .contentShape(card)
        .padding(.leading, indent)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: inCard ? .local : .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        previous = sidebar.current(in: space)
                        clickRenames =
                            selected && sidebar.selection.isEmpty && NSApp.currentEvent?.timestamp != renameEndingClick
                        if !inCard { press() }
                    }
                    guard !inCard, !picking else { return }
                    chrome.grab(
                        SidebarRowGrab(
                            item: item, isPinned: row.isPinned, glyph: glyph, location: value.location,
                            start: value.startLocation, previous: previous, members: heldMembers),
                        with: drag, layout: layout)
                }
                .onEnded { value in
                    pressed = false
                    let members = heldMembers
                    heldMembers = []
                    let renames = clickRenames
                    clickRenames = false
                    guard !picking else {
                        picking = false
                        return
                    }
                    guard inCard else {
                        let dragging = drag?.entry?.id == id
                        chrome.drop(with: drag, layout: layout)
                        if !members.isEmpty, !dragging { sidebar.perform(.select(content)) }
                        if renames, members.isEmpty, !dragging { renaming = true }
                        return
                    }
                    guard CGRect(origin: .zero, size: size).contains(value.location) else { return }
                    layout.dismissSidebar()
                    sidebar.perform(.show(content))
                },
            including: renaming ? .subviews : .all
        )
        .simultaneousGesture(TapGesture(count: 2).onEnded { if !inCard { renaming = true } })
        .odyToolTip(
            inCard || renaming || dragged || combining
                ? nil
                : OdyToolTipConfiguration(
                    title: row.title,
                    subtitle: "Double-click to rename",
                    delay: OdyToolTipConfiguration.rowDelay,
                    priority: 0)
        )
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: {
            size = $0
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: 0) {
                if row.hasPeek {
                    PeekBadge(favicon: chrome.peekFavicon(of: content))
                } else if showsButton {
                    if showsShareButton { ShareThisTabButton { sidebar.perform(.share(content)) } }
                    SidebarCellButton(glyph: glyph) { close(row, keepingPinned: glyph == .minus) }
                        .odyToolTip(
                            glyph == .minus ? "Close and Keep Pinned" : "Archive this tab",
                            shortcut: current ? chrome.archiveShortcut : nil,
                            delay: OdyToolTipConfiguration.controlDelay,
                            priority: 1
                        )
                }
            }
            .padding(.trailing, 6)
        }
        .scaleEffect(pressed ? 0.99 : 1)
        .animation(.easeOut(duration: 0.1), value: pressed)
        .opacity(!inCard && drag?.settling == true && (drag?.stack.first?.id ?? drag?.entry?.id) == id ? 0 : 1)
        .keyframeAnimator(initialValue: 1.0, trigger: bounces) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            MoveKeyframe(0.89)
            SpringKeyframe(1, duration: 0.24, spring: Spring(response: 0.24, dampingRatio: 1))
        }
        .popover(
            isPresented: $pickingIcon,
            attachmentAnchor: .rect(.rect(CGRect(x: 6 + indent, y: 2, width: 24, height: 36))), arrowEdge: .bottom
        ) {
            SpaceIconPicker(selection: row.icon) { sidebar.perform(.setTabIcon(content, to: $0)) }
        }
        .frame(height: 40)
        .onPagedHover { hovering = $0 }
        .tabPreviewAnchor(
            chrome: chrome, layout: layout, content: content, hovering: hovering,
            eligible: row.isPinned && !inCard && row.isInShownSpace && !pressed && !renaming && !pickingIcon
        )
        .sidebarDragFrame { if !inCard { drag?.rows[id] = SidebarDrag.RowFrame(rect: $0, spaceID: space.rawValue) } }
        .onDisappear { if !inCard { drag?.rows[id] = nil } }
        .onChange(of: row.wantsRename, initial: true) { _, wants in
            guard !inCard, wants else { return }
            sidebar.perform(.tookRename(item))
            renaming = true
        }
        .platformContextMenu(isEnabled: inCard ? row.allowsCardMenu : row.allowsMenu) {
            chrome.tabMenu(for: content, changeIcon: { Task { pickingIcon = true } }, rename: { renaming = true })
        }
    }

    private func close(_ row: TabRowState, keepingPinned: Bool) {
        if keepingPinned {
            bounces += 1
            sidebar.perform(.close(content))
        } else if row.isPinned {
            sidebar.perform(.archivePinned(content))
        } else {
            sidebar.perform(.close(content))
        }
    }

    private func press() {
        picking = SidebarRowPress.picks
        guard picking else {
            let members = sidebar.selection
            if members.contains(item) { return heldMembers = members }
            return sidebar.perform(.select(content))
        }
        sidebar.perform(SidebarRowPress.toggles ? .toggleSelection(item) : .extendSelection(to: item))
    }

    private func renameField(_ row: TabRowState) -> some View {
        InlineRenameField(layout: layout, text: row.savedTitle) { title in
            guard renaming else { return }
            renaming = false
            if row.hasCustomTitle || title != row.savedTitle { sidebar.perform(.renameTab(content, to: title)) }
        } onCancel: { event in
            renameEndingClick = event?.timestamp
            renaming = false
        }
        .frame(height: 19)
    }
}
