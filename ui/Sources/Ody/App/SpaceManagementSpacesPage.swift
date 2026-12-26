import AppKit
import OdyDomain
import SwiftUI

struct SpaceManagementSpacesPage: View {
    static func contentWidth(for spaces: Int) -> CGFloat { 264 * CGFloat(spaces) + 216 }

    let model: WindowModel
    let layout: WindowLayoutController
    let progress: CGFloat
    let pageInset: CGFloat
    @State private var scroll: CGFloat
    @State private var drag: SpaceManagementDrag?

    init(model: WindowModel, layout: WindowLayoutController, progress: CGFloat, pageInset: CGFloat) {
        self.model = model
        self.layout = layout
        self.progress = progress
        self.pageInset = pageInset
        _scroll = State(initialValue: layout.spacesPageScroll)
    }

    var body: some View {
        GeometryReader { geometry in
            let viewport = SpaceManagementViewport(
                width: geometry.size.width, spaces: model.spaces.count, scroll: scroll, pageInset: pageInset,
                progress: progress)
            ScrollView(.horizontal) {
                HStack(spacing: 24) {
                    ForEach(Array(model.spaces.enumerated()), id: \.element.id) { index, space in
                        let isDragged = drag?.spaceID == space.id
                        SpaceManagementCollectionViewItem(model: model, layout: layout, space: space) {
                            move(space.id, from: index, by: $0)
                        } dropped: {
                            drop()
                        }
                        .frame(width: 240, height: max(geometry.size.height - 96, 0))
                        .offset(x: shift(forCardAt: index))
                        .animation(.spring(response: 0.3, dampingFraction: 0.85), value: drag?.target)
                        .offset(isDragged ? drag?.translation ?? .zero : .zero)
                        .scaleEffect(isDragged ? 1.03 : 1)
                        .opacity(isDragged ? 0.9 : 1)
                        .zIndex(isDragged ? 1 : 0)
                    }
                    SpaceManagementAddSpaceView(model: model)
                }
                .padding(.horizontal, 24)
                .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                .background {
                    SpaceScroller(axis: .horizontal, insets: NSEdgeInsets(top: 0, left: 20, bottom: 8, right: 20))
                    ScrollTracking(offset: scroll) { offset in
                        guard progress >= 1 else { return }
                        scroll = offset
                        layout.spacesPageScroll = offset
                    }
                }
            }
            .coordinateSpace(name: SpaceManagementDrag.space)
            .frame(width: viewport.clip + viewport.travel)
            .offset(x: -viewport.travel)
            .frame(width: viewport.clip, alignment: .leading)
            .clipped()
            .frame(width: geometry.size.width, alignment: .leading)
        }
    }

    private func shift(forCardAt index: Int) -> CGFloat {
        guard let drag, index != drag.source else { return 0 }
        if drag.source < drag.target, index > drag.source, index <= drag.target { return -264 }
        if drag.source > drag.target, index >= drag.target, index < drag.source { return 264 }
        return 0
    }

    private func move(_ spaceID: UUID, from index: Int, by translation: CGSize) {
        if drag == nil { drag = SpaceManagementDrag(spaceID: spaceID, source: index) }
        guard drag?.spaceID == spaceID else { return }
        drag?.translation = translation
        let slots = Int((translation.width / 264).rounded())
        drag?.target = min(max(index + slots, 0), model.spaces.count - 1)
    }

    private func drop() {
        guard let drag else { return }
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            model.features.spaces.move(SpaceID(drag.spaceID), to: drag.target)
            self.drag = nil
        }
    }
}

private struct ScrollTracking: NSViewRepresentable {
    let offset: CGFloat
    let scrolled: (CGFloat) -> Void

    func makeNSView(context: Context) -> Tracker { Tracker(offset: offset, scrolled: scrolled) }

    func updateNSView(_ view: Tracker, context: Context) { view.scrolled = scrolled }

    final class Tracker: NSView {
        var scrolled: (CGFloat) -> Void
        private var offset: CGFloat?

        init(offset: CGFloat, scrolled: @escaping (CGFloat) -> Void) {
            self.offset = offset
            self.scrolled = scrolled
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func layout() {
            super.layout()
            guard let target = offset, bounds.width > 0, let scrollView = enclosingScrollView else { return }
            offset = nil
            let clip = scrollView.contentView
            let origin = NSPoint(x: target, y: clip.bounds.minY)
            clip.scroll(to: clip.constrainBoundsRect(NSRect(origin: origin, size: clip.bounds.size)).origin)
            scrollView.reflectScrolledClipView(clip)
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(clipScrolled), name: NSView.boundsDidChangeNotification, object: clip)
            if clip.bounds.minX != target { scrolled(clip.bounds.minX) }
        }

        @objc private func clipScrolled(_ notification: Notification) {
            if let clip = notification.object as? NSClipView { scrolled(clip.bounds.minX) }
        }
    }
}

private struct SpaceManagementDrag {
    static let space = "SpaceManagementSpacesPage"

    let spaceID: UUID
    let source: Int
    var target: Int
    var translation = CGSize.zero

    init(spaceID: UUID, source: Int) {
        self.spaceID = spaceID
        self.source = source
        target = source
    }
}

private struct SpaceManagementViewport {
    let travel: CGFloat
    let clip: CGFloat

    init(width: CGFloat, spaces: Int, scroll: CGFloat, pageInset: CGFloat, progress: CGFloat) {
        let progress = min(max(progress, 0), 1)
        let row = 264 * CGFloat(spaces) + 96
        var edge = width
        if row > width {
            let settled = width + scroll
            let card = ((settled - 24) / 264).rounded(.down)
            if settled > row - 72 {
                edge = max(width, row - scroll)
            } else if card >= 0, settled > 24 + card * 264, settled < 264 + card * 264 {
                edge = 264 + card * 264 - scroll
            }
        }
        travel = (edge - width) * (1 - progress)
        clip = min(width + pageInset * (1 - progress), edge - travel)
    }
}

private struct SpaceManagementCollectionViewItem: View {
    let model: WindowModel
    let layout: WindowLayoutController
    let space: SidebarSpace
    var moved: ((CGSize) -> Void)?
    var dropped: (() -> Void)?
    @State private var isPickingIcon = false
    @State private var isEditingName = false
    @Environment(\.windowColorScheme) private var windowColorScheme

    var body: some View {
        let spaceTheme = model.features.spaces.theme(of: space)
        let background = spaceTheme.background[windowColorScheme]
        let appearance = background.contentOverBackgroundAppearance
        let theme = Theme(palette: spaceTheme.semanticColorPalette[appearance.colorScheme], appearance: appearance)
        let pinnedRows = model.visiblePinnedRows(in: space.id, sectionCollapsed: false)
        let unpinned = model.state.tabs(in: space.id, pinned: false)
        let global = model.state.isGlobal(space.id)
        VStack(alignment: .leading, spacing: 0) {
            if global {
                SpaceManagementCardHeader(
                    model: model, space: space, isPickingIcon: $isPickingIcon, isEditingName: $isEditingName
                )
                .padding([.horizontal, .top], 8)
            } else {
                ProfileIndicatorView(model: model, space: space)
                    .frame(height: 37, alignment: .top)
                    .padding([.horizontal, .top], 8)
            }
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(pinnedRows) { pinnedRow in
                        switch pinnedRow.entry {
                        case .tab(let tab):
                            row(tab, depth: pinnedRow.depth)
                        case .folder(let folder):
                            FolderRowView(
                                sidebar: model.sidebar, chrome: model.rowChrome, layout: layout,
                                folder: FolderID(folder.id), space: SpaceID(space.id), depth: pinnedRow.depth,
                                isExpanded: pinnedRow.isExpanded, isPeeked: pinnedRow.isPeeked, place: .card
                            )
                            .transition(.opacity)
                        case .splitView(_, let tabs):
                            ForEach(tabs) { row($0, depth: pinnedRow.depth) }
                        }
                    }
                    if global, !unpinned.isEmpty {
                        ClearDivider(model: model, spaceID: space.id, showsClear: true, inCard: true)
                    }
                    ForEach(unpinned) { row($0) }
                }
                .padding([.horizontal, .bottom], 8)
                .animation(
                    .timingCurve(0.25, 0.1, 0.25, 1, duration: 0.12),
                    value: pinnedRows.map(\.id) + unpinned.map(\.id)
                )
                .background { SpaceScroller() }
            }
            footer(isDark: appearance == .dark)
        }
        .environment(\.colorScheme, appearance.colorScheme)
        .environment(\.theme, theme)
        .background {
            WindowSurface(background: background, renderer: .swiftUI)
                .environment(\.colorScheme, appearance.colorScheme)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .background {
            let presentation = model.features.spaces.styling
            SpaceStyleEditorAnchor(
                isPresented: presentation?.space.rawValue == space.id && presentation?.origin == .library,
                atPointer: true,
                onClose: { [model] in model.features.spaces.dismissStyleEditor() }
            ) { WindowSpaceStyleEditorView(spaces: model.features.spaces) }
        }
        .background {
            let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
            ShadowView(shape: shape, color: .black.opacity(0.15), radius: 12, y: 1)
                .background {
                    shape.fill(appearance.colorScheme == .dark ? Color.black.opacity(0.5) : .white.opacity(0.85))
                }
        }
    }

    private func footer(isDark: Bool) -> some View {
        HStack(spacing: 0) {
            SpaceManagementDraggerView()
                .gesture(
                    DragGesture(minimumDistance: 3, coordinateSpace: .named(SpaceManagementDrag.space))
                        .onChanged { moved?($0.translation) }
                        .onEnded { _ in dropped?() }
                )
            Spacer(minLength: 0)
            PointerMenuButton {
                SpaceMenu(model: model, space: space, inLibrary: true) {
                    isPickingIcon = true
                } rename: {
                    isEditingName = true
                } editTheme: {
                    model.features.spaces.presentStyleEditor(for: SpaceID(space.id), from: .library)
                }
                .make()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .bold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SpaceManagementControlStyle())
            .odyToolTip("More options")
            .accessibilityLabel("More options")
        }
        .foregroundStyle(isDark ? Color.white.opacity(0.55) : .black.opacity(0.5))
        .padding(8)
    }

    private func row(_ tab: SidebarTab, depth: Int = 0) -> some View {
        TabRow(
            sidebar: model.sidebar, chrome: model.rowChrome, layout: layout, item: .tab(TabID(tab.id)),
            content: ContentID(tab.id), space: SpaceID(space.id), depth: depth, place: .card
        )
        .transition(.opacity)
    }
}

private struct SpaceManagementDraggerView: View {
    @State private var isHovered = false

    var body: some View {
        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
            .font(.system(size: 13, weight: .semibold))
            .frame(width: 28, height: 28)
            .background(isHovered ? ARCUIColor.grayA4 : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .onHover { inside in
                isHovered = inside
                if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
            }
            .odyToolTip("Drag to Reorder Space")
            .accessibilityLabel("Drag to Reorder Space")
    }
}

private struct SpaceManagementControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverFill(configuration: configuration)
    }

    private struct HoverFill: View {
        let configuration: Configuration
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .background(
                    isHovered ? ARCUIColor.grayA4 : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .onHover { isHovered = $0 }
        }
    }
}

private struct SpaceManagementAddSpaceView: View {
    let model: WindowModel
    @State private var isActivated = false

    var body: some View {
        Button {
            model.features.spaces.beginCreation()
        } label: {
            CircularProgressView(symbol: "plus", isActivated: isActivated)
                .frame(width: 48, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .odyToolTip("New Space")
        .accessibilityLabel("New Space")
        .onHover { isActivated = $0 }
    }
}
