import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct FolderRowView: View {
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let folder: FolderID
    let space: SpaceID
    let depth: Int
    let isExpanded: Bool
    let isPeeked: Bool
    var place = SidebarRowPlace.sidebar
    @State private var hovering = false
    @State private var pointerInside = false
    @State private var toggledDuringHover = false
    @State private var leadingHovered = false
    @State private var pressed = false
    @State private var renaming = false
    @State private var pickingIcon = false
    @State private var picking = false
    @State private var heldMembers: [ItemID] = []
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    private var item: ItemID { .folder(folder) }

    var body: some View {
        if let row = sidebar.folder(folder, in: space) { body(of: row) }
    }

    @ViewBuilder
    private func body(of row: FolderRowState) -> some View {
        let id = folder.rawValue
        let inCard = place == .card
        let indent = CGFloat(depth) * 16
        let dragged = !inCard && drag?.grab?.lead == item
        let isDropTarget = !inCard && drag?.target?.placement.entered == folder
        let isDragActive = !inCard && (drag?.grab != nil || drag?.isLinkDrag == true)
        let previewed = !inCard && layout.sidebarPreview?.id == id
        let canShowHoverContent =
            !inCard && !isDragActive && !pressed && !renaming && !pickingIcon && row.allowsHover
            && !layout.isPaging && layout.sidebarPresentation != .hidden
        let canPreview =
            canShowHoverContent && !layout.holdsHover && !isExpanded && !toggledDuringHover && row.warning == nil
            && row.previews && (hovering || previewed) && row.hasTabs
        let multiSelected = !inCard && row.isMultiSelected
        let iconState = FolderIconState.row(
            isExpanded: isExpanded, isPeeked: isPeeked, isDropTarget: isDropTarget, leadingHovered: leadingHovered,
            isDragActive: isDragActive)
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)

        HStack(spacing: 0) {
            FolderIcon(state: iconState, customIcon: row.icon, theme: theme)
                .frame(width: FolderIcon.size.width, height: FolderIcon.size.height)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
                .onPagedHover { leadingHovered = $0 }
            Group {
                if renaming {
                    renameField(row)
                } else {
                    Text(row.displayTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .modifier(LiveFolderReveal(start: inCard || !row.isManaged ? nil : row.revealStart))
                }
            }
            .foregroundStyle(theme.foreground)
            .padding(.leading, 6)
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .padding(.trailing, row.warning == nil ? 10 : 34)
        .frame(height: 36)
        .background {
            card.fill(
                isDropTarget
                    ? theme.maxContrast.opacity(0.5)
                    : multiSelected
                        ? theme.multiSelectedCard : (hovering || previewed) && !dragged ? theme.itemFill : .clear)
        }
        .contentShape(card)
        .padding(.leading, indent)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: inCard ? .local : .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        if !inCard { press() }
                    }
                    guard !inCard, !picking else { return }
                    drag?.update(
                        SidebarGrab(lead: item, members: heldMembers, origin: .pinned), at: value.location,
                        start: value.startLocation, layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    heldMembers = []
                    guard !picking else {
                        picking = false
                        return
                    }
                    guard inCard else {
                        let dragging = drag?.grab?.lead == item
                        drag?.finish(layout: layout)
                        if !dragging {
                            toggledDuringHover = pointerInside
                            sidebar.perform(.clearSelection)
                            sidebar.perform(.toggleFolder(folder))
                        }
                        return
                    }
                    sidebar.perform(.toggleFolder(folder))
                },
            including: renaming ? .subviews : .all
        )
        .odyToolTip(
            canShowHoverContent && row.warning != nil && !previewed
                ? OdyToolTipConfiguration(title: row.displayTitle, delay: OdyToolTipConfiguration.rowDelay) : nil
        )
        .overlay(alignment: .trailing) {
            if let warning = row.warning {
                Button {
                    sidebar.perform(.openFolderWarning(folder, in: space))
                } label: {
                    Image(systemName: warning.symbol).frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .foregroundStyle(theme.foreground)
                .accessibilityLabel(warning.message)
                .odyToolTip(warning.message, delay: OdyToolTipConfiguration.controlDelay, priority: 1)
                .padding(.trailing, 6)
            }
        }
        .scaleEffect(pressed ? 0.99 : 1)
        .animation(.easeOut(duration: 0.1), value: pressed)
        .opacity(!inCard && drag?.settling == true && drag?.grab?.lead == item ? 0 : 1)
        .popover(
            isPresented: $pickingIcon,
            attachmentAnchor: .rect(.rect(CGRect(x: 6 + indent, y: 2, width: 24, height: 36))), arrowEdge: .bottom
        ) {
            SpaceIconPicker(selection: row.icon) { sidebar.perform(.setFolderIcon(folder, to: $0)) }
        }
        .onChange(of: pickingIcon) { _, open in layout.setHold(.popover, open) }
        .frame(height: 40)
        .onPagedHover { hovering = $0 }
        .onHover { inside in
            pointerInside = inside
            if !inside { toggledDuringHover = false }
        }
        .modifier(SidebarPreviewAnchor(layout: layout, id: id, hovering: hovering, enabled: canPreview))
        .sidebarDragFrame { rect in
            if !inCard { drag?.rows[item] = SidebarDrag.RowFrame(rect: rect, space: space) }
        }
        .onDisappear { if !inCard { drag?.rows[item] = nil } }
        .onChange(of: row.isEditing, initial: true) { _, editing in
            if !inCard, editing { renaming = true }
        }
        .platformContextMenu(isEnabled: inCard ? row.allowsCardMenu : row.allowsMenu) {
            FolderRowMenu(
                sidebar: sidebar, chrome: chrome, row: row, changeIcon: { Task { pickingIcon = true } },
                rename: { renaming = true }
            ).make()
        }
    }

    private func press() {
        picking = SidebarRowPress.picks
        guard picking else {
            let members = sidebar.selection
            if members.contains(item) { heldMembers = members }
            return
        }
        sidebar.perform(SidebarRowPress.toggles ? .toggleSelection(item) : .extendSelection(to: item))
    }

    private func renameField(_ row: FolderRowState) -> some View {
        InlineRenameField(
            layout: layout, text: row.title, placeholder: "Folder Title", weight: .semibold
        ) { title in
            guard renaming else { return }
            renaming = false
            sidebar.perform(.endFolderEditing(folder))
            sidebar.perform(.renameFolder(folder, to: title))
        } onCancel: { _ in
            guard renaming else { return }
            renaming = false
            sidebar.perform(.endFolderEditing(folder))
            if row.title.isEmpty { sidebar.perform(.renameFolder(folder, to: "")) }
        }
        .frame(height: 19)
    }
}

extension FolderIconState {
    static func row(
        isExpanded: Bool, isPeeked: Bool, isDropTarget: Bool, leadingHovered: Bool, isDragActive: Bool
    ) -> FolderIconState {
        if isExpanded || isDropTarget { return .expanded }
        if isPeeked {
            if isDragActive { return .collapsed }
            return leadingHovered ? .peekedOpen : .peekedClosed
        }
        return .collapsed
    }
}
