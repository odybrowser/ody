import ODK
import OdyApplication
import SwiftUI
import UniformTypeIdentifiers

struct SidebarView: View {
    let model: WindowModel
    let layout: WindowLayoutController
    @State private var overLibraryButton = false
    @State private var overFlyout = false
    @State private var showingFlyout = false
    @State private var flyoutHeight: CGFloat = 0
    @State private var bannerHeight: CGFloat = 0
    @State private var pointerInside = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let recent = showingFlyout ? model.libraryModel.flyoutEntries : []
        let flyoutVisible = !recent.isEmpty
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                SidebarHeader(model: model, layout: layout)
                SidebarPagingContainerView(model: model, layout: layout, showsDownloads: flyoutVisible)
            }
            .mask(alignment: .bottom) {
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(
                        colors: [.black, flyoutVisible ? .clear : .black], startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: 112)
                    (flyoutVisible ? Color.clear : Color.black)
                        .frame(height: max(0, flyoutHeight - 6))
                }
            }
            .overlay(alignment: .bottom) {
                if flyoutVisible {
                    DownloadsFlyout(library: model.libraryModel, entries: recent)
                        .sidebarMenuExclusion(includingItemMenus: true)
                        .onGeometryChange(for: CGFloat.self) {
                            $0.size.height
                        } action: {
                            flyoutHeight = $0
                        }
                        .onHover { overFlyout = $0 }
                        .onDisappear { overFlyout = false }
                        .offset(y: 6)
                        .transition(reduceMotion ? .opacity : .offset(y: 12).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: flyoutVisible)
            let showsBanner = model.softwareUpdate.sidebarBanner != nil
            if showsBanner { Color.clear.frame(height: bannerHeight) }
            VStack(spacing: 0) {
                MediaControlsView(model: model)
                spaces
            }
            .overlay(alignment: .top) {
                if showsBanner {
                    Color.clear.frame(height: 0)
                        .overlay(alignment: .bottom) {
                            SidebarBannerView(softwareUpdate: model.softwareUpdate) {
                                model.newTab(SoftwareUpdate.releasesURL)
                            }
                            .padding(.horizontal, 6)
                            .padding(.bottom, 6)
                            .onPreferenceChange(SidebarBannerHeight.self) { bannerHeight = $0 + 6 }
                        }
                }
            }
        }
        .overlay(alignment: .trailing) {
            EdgeFeedbackView(progress: layout.spaceCreationPull.progress, reveal: layout.spaceCreationPull.reveal)
        }
        .task(id: overLibraryButton || overFlyout) {
            if overLibraryButton || overFlyout {
                showingFlyout = true
            } else if showingFlyout {
                try? await Task.sleep(for: .milliseconds(300))
                if !Task.isCancelled { showingFlyout = false }
            }
        }
        .onChange(of: model.library == nil) {
            overLibraryButton = false
            overFlyout = false
            showingFlyout = false
            pointerInside = false
        }
        .frame(width: layout.sidebarWidth, alignment: .leading)
        .onHover { pointerInside = $0 }
        .environment(\.sidebarRevealsControls, pointerInside || layout.sidebarPresentation == .floating)
        .animation(.easeInOut(duration: 0.19), value: pointerInside)
    }

    private var spaces: some View {
        let creation = layout.dockSpaceCreationProgress
        let fade = (1 - creation) * (model.spaceCreation == nil ? 1 : 0.86)
        return HStack(spacing: 2) {
            LibraryButton(
                library: model.libraryModel, shortcut: model.keyBindings.state.shortcut(for: "viewLibrary")
            )
            .modifier(DockHoverFill())
            .onHover { overLibraryButton = $0 }
            .opacity(fade)
            .allowsHitTesting(creation == 0)
            if model.sidebarContext == .global {
                SidebarDock(model: model, layout: layout)
            } else {
                Spacer(minLength: 0)
            }
            SidebarPlusButton(model: model, layout: layout)
                .modifier(DockHoverFill())
                .opacity(fade)
                .allowsHitTesting(creation == 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }
}

private struct DockHoverFill: ViewModifier {
    @State private var hovered = false
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(theme.dockHoverFill)
                    .opacity(hovered ? 1 : 0)
            }
            .onHover { hovered = $0 }
            .animation(.easeInOut(duration: 0.25), value: hovered)
    }
}

extension EnvironmentValues {
    @Entry var sidebarRevealsControls = false
}

@MainActor
enum SpaceDeletion {
    static func confirm(_ space: SidebarSpace, in model: WindowModel) {
        guard !model.state.tabs(in: space.id).isEmpty, let window = model.window else {
            return model.deleteSpace(space.id)
        }
        DialogSheet.present(on: window) { [weak model] dismiss in
            DeleteSpaceDialog(name: space.name, cancel: dismiss) {
                dismiss()
                model?.deleteSpace(space.id)
            }
        }
    }
}

private struct DeleteSpaceDialog: View {
    let name: String
    let cancel: () -> Void
    let delete: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 62, height: 62).accessibilityHidden(
                true)
            DialogText(
                title: "Delete your “\(name)” Space?", message: "This will archive all the tabs and folders inside it."
            )
            .padding(.top, 17)
            .padding(.trailing, 10)
            HStack(spacing: 8) {
                Spacer()
                DialogButtonView(
                    title: "Cancel", kind: .cancel,
                    fillColor: dark ? Color(red: 0.19, green: 0.19, blue: 0.37) : nil,
                    borderColor: dark ? Color(red: 0.37, green: 0.36, blue: 0.64) : nil, action: cancel)
                DialogButtonView(
                    title: "Delete", kind: .destructive,
                    fillColor: dark ? Color(red: 0.96, green: 0.23, blue: 0.10) : nil, action: delete)
            }
            .padding(.top, 36)
        }
        .padding(.leading, 38)
        .padding(.trailing, 28)
        .padding(.top, 37)
        .padding(.bottom, 27)
        .frame(width: 450)
        .background(DialogColor.sheet)
    }
}

private struct SidebarDock: View {
    let model: WindowModel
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
                        model: model, layout: layout, item: item, selection: selection, isHovered: isHovered,
                        compact: compact
                    )
                    .scaleEffect(isCreation ? 0.5 + 0.5 * creation : 1)
                    .opacity(isCreation ? creation : 1)
                    .frame(width: width, height: 32)
                    .sidebarDragFrame { if case .space(let id) = item { drag?.dockItems[id] = $0 } }
                    .onDisappear { if case .space(let id) = item { drag?.dockItems[id] = nil } }
                    .onHover { inside in hovered = inside ? item : hovered == item ? nil : hovered }
                }
            }
            if normal.total + (open.total - normal.total) * creation <= geometry.size.width {
                row.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) { row }
                        .onAppear { proxy.scrollTo(WindowLayoutPage.space(model.selectedSpaceID), anchor: .center) }
                        .onChange(of: geometry.size.width) {
                            proxy.scrollTo(WindowLayoutPage.space(model.selectedSpaceID), anchor: .center)
                        }
                        .onChange(of: model.selectedSpaceID) { _, id in
                            withAnimation(.easeOut(duration: 0.16)) {
                                proxy.scrollTo(WindowLayoutPage.space(id), anchor: .center)
                            }
                        }
                }
            }
        }
        .frame(height: 32)
        .onChange(of: model.spaceCreationIndex) { _, index in
            if let index { creationIndex = index }
        }
    }

    private var items: [WindowLayoutPage] {
        var items = model.spaces.map { WindowLayoutPage.space($0.id) }
        items.insert(.spaceCreation, at: min(model.spaceCreationIndex ?? creationIndex, items.count))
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
    let model: WindowModel
    let layout: WindowLayoutController
    let item: WindowLayoutPage
    let selection: CGFloat
    let isHovered: Bool
    let compact: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        switch item {
        case .space(let id):
            if let space = model.state.space(id) {
                Button {
                    model.selectSpace(space.id)
                } label: {
                    content(icon: space.icon, tint: tint(space))
                }
                .buttonStyle(PressStyle())
                .odyToolTip(space.name)
                .accessibilityLabel(space.name)
                .spaceContextMenu(isEnabled: !model.coversWindow) {
                    SpaceMenu(model: model, layout: layout, space: space)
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

    private func tint(_ space: SidebarSpace) -> Color {
        guard let windowTheme = model.customTheme(of: space) else { return theme.dockInk }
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

        func body(content: Content) -> some View {
            if isEmoji {
                content.grayscale(1).colorMultiply(Color(white: isDark ? 0.8 : 0.5))
            } else {
                content
            }
        }
    }
}

struct PinnedExtensionsGrid: View {
    struct Layout {
        let rows: Int
        let columns: Int
        let tileWidth: CGFloat

        init(count: Int, width: CGFloat) {
            guard count > 0 else {
                rows = 0
                columns = 0
                tileWidth = 0
                return
            }
            let inner = max(0, width - 16)
            let most = max(1, Int(floor((inner + 8) / 36)))
            let perRow = min(count, most)
            rows = max(1, (count + perRow - 1) / perRow)
            columns = max(1, (count + rows - 1) / rows)
            tileWidth = (inner - CGFloat(columns - 1) * 8) / CGFloat(columns)
        }

        var height: CGFloat { rows > 0 ? CGFloat(rows) * 28 + CGFloat(rows - 1) * 8 : 0 }

        func origin(of index: Int) -> CGPoint {
            CGPoint(x: CGFloat(index % columns) * (tileWidth + 8), y: CGFloat(index / columns) * 36)
        }
    }

    let model: WindowModel
    let layout: WindowLayoutController
    let actions: [ExtensionAction]

    static func height(for count: Int, in width: CGFloat) -> CGFloat {
        Layout(count: count, width: width).height
    }

    var body: some View {
        let grid = Layout(count: actions.count, width: layout.sidebarWidth)
        ZStack(alignment: .topLeading) {
            ForEach(Array(actions.enumerated()), id: \.element.id) { index, action in
                let origin = grid.origin(of: index)
                PinnedExtensionTile(model: model, action: action, width: grid.tileWidth)
                    .padding(.leading, origin.x)
                    .padding(.top, origin.y)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: grid.height, alignment: .top)
    }
}

private struct PinnedExtensionTile: View {
    let model: WindowModel
    let action: ExtensionAction
    let width: CGFloat
    @State private var hovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        Button {
            model.runExtension(action.id)
        } label: {
            ExtensionActionIcon(action: action)
                .frame(width: width, height: 28)
                .background(shape.fill(hovering ? theme.itemHoveredFill : theme.itemFill))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onPagedHover { hovering = $0 }
        .animation(.easeOut(duration: hovering ? 0.14 : 0.1), value: hovering)
        .overlay { SecondaryClick { model.showExtensionMenu(for: action.id) } }
        .odyToolTip(action.tooltip.isEmpty ? action.name : action.tooltip)
        .accessibilityLabel(action.name)
    }
}

struct FavoritesGrid: View {
    struct Layout {
        let rows: Int
        let columns: Int
        let tileWidth: CGFloat

        init(count: Int, width: CGFloat) {
            let most = min(4, max(1, Int((width - 8) / 55)))
            rows = max(1, (count + most - 1) / most)
            columns = max(1, (count + rows - 1) / rows)
            tileWidth = (width - 16 - CGFloat(columns - 1) * 8) / CGFloat(columns)
        }

        var height: CGFloat { CGFloat(rows) * 47 + CGFloat(rows - 1) * 8 }

        func origin(of index: Int) -> CGPoint {
            CGPoint(x: CGFloat(index % columns) * (tileWidth + 8), y: CGFloat(index / columns) * 55)
        }
    }

    struct Slot: Identifiable {
        static let gapID = UUID()
        let id: UUID
        let tab: SidebarTab?
        var splitTabs: [SidebarTab]?
        var isLifted = false

        init(id: UUID, tab: SidebarTab?, splitTabs: [SidebarTab]? = nil, isLifted: Bool = false) {
            self.id = id
            self.tab = tab
            self.splitTabs = splitTabs
            self.isLifted = isLifted
        }

        init(_ entry: SidebarEntry) {
            switch entry {
            case .tab(let tab): self.init(id: tab.id, tab: tab)
            case .folder(let folder): self.init(id: folder.id, tab: nil)
            case .splitView(let id, let tabs): self.init(id: id, tab: nil, splitTabs: tabs)
            }
        }
    }

    let model: WindowModel
    let layout: WindowLayoutController
    let profileID: UUID
    let favorites: [SidebarEntry]
    let drag: SidebarDrag?

    private var showsHint: Bool {
        favorites.isEmpty
            && (model.state.profile(profileID)?.dismissedFavoritesHint != true
                || drag?.revealedFavoritesProfile == profileID)
    }

    private var slots: [Slot] { Self.slots(favorites, drag: drag) }

    private var grid: Layout {
        Layout(count: slots.filter { !$0.isLifted }.count, width: layout.sidebarWidth)
    }

    static func slots(_ favorites: [SidebarEntry], drag: SidebarDrag?) -> [Slot] {
        guard let drag, let dragged = drag.entry else { return favorites.map(Slot.init) }
        var slots = favorites.filter { $0.id != dragged.id }.map(Slot.init)
        if let target = drag.target, target.section == .favorites {
            slots.insert(Slot(id: Slot.gapID, tab: nil), at: min(target.index, slots.count))
        }
        if favorites.contains(where: { $0.id == dragged.id }) {
            var lifted = Slot(dragged)
            lifted.isLifted = true
            slots.append(lifted)
        }
        return slots
    }

    var height: CGFloat {
        if showsHint { return 105.5 }
        return favorites.isEmpty ? 0 : grid.height + 16
    }

    var body: some View {
        let slots = self.slots
        let grid = self.grid
        return ZStack(alignment: .topLeading) {
            if showsHint {
                FavoritesHint(
                    isTargeted: drag?.target?.section == .favorites,
                    dismiss: model.state.profile(profileID)?.dismissedFavoritesHint == true
                        ? nil : { model.dismissFavoritesHint(for: profileID) })
            }
            ForEach(Array(slots.enumerated()), id: \.element.id) { index, slot in
                let origin = grid.origin(of: slot.isLifted ? 0 : index)
                Group {
                    if let tab = slot.tab {
                        FavoriteTile(
                            model: model, layout: layout, tab: tab, width: grid.tileWidth, isShown: drag != nil)
                    } else if let tabs = slot.splitTabs {
                        FavoriteSplitTile(
                            model: model, layout: layout, splitID: slot.id, tabs: tabs, width: grid.tileWidth)
                    } else {
                        Color.clear.sidebarDragFrame { drag?.gap = $0 }
                    }
                }
                .frame(width: grid.tileWidth, height: 47)
                .padding(.leading, origin.x)
                .padding(.top, origin.y)
                .opacity(slot.isLifted ? 0 : 1)
            }
        }
        .animation(.spring(response: 0.23, dampingFraction: 1), value: slots.filter { !$0.isLifted }.map(\.id))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding([.horizontal, .top], 8)
        .frame(height: height, alignment: .top)
    }
}

private struct FavoritesHint: View {
    let isTargeted: Bool
    let dismiss: (() -> Void)?
    @Environment(\.theme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(spacing: 4) {
            Image(systemName: "star.circle.fill")
                .font(.system(size: 17))
                .padding(.bottom, 2)
                .accessibilityHidden(true)
            Text("Drag to add Favorites")
                .font(.system(size: 13, weight: .semibold))
            Text("Favorites keep your most used sites and apps close")
                .font(.system(size: 12))
                .foregroundStyle(theme.foreground.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 150)
        }
        .foregroundStyle(theme.foreground)
        .frame(maxWidth: .infinity)
        .frame(height: 94)
        .background(theme.modalButtonFill.opacity(0.28), in: shape)
        .overlay {
            shape.strokeBorder(theme.folderBackFill.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: [6, 4]))
        }
        .overlay(alignment: .topTrailing) {
            if let dismiss {
                Button(action: dismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(theme.foreground.opacity(0.7))
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
                .accessibilityIdentifier("sidebarFavoritesEmptyStateDismissButton")
                .padding(2)
            }
        }
        .opacity(isTargeted ? 0.35 : 1)
    }
}

private struct FavoriteTile: View {
    let model: WindowModel
    let layout: WindowLayoutController
    let tab: SidebarTab
    let width: CGFloat
    let isShown: Bool
    @State private var hovering = false
    @State private var pressed = false
    @State private var pickingIcon = false
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    private func press() {
        let event = NSApp.currentEvent
        let down = event?.type == .leftMouseDown
        let flags = (down ? event?.modifierFlags ?? [] : NSEvent.modifierFlags)
            .intersection([.command, .shift, .option, .control])
        if flags == .command, !down || event?.clickCount == 1 {
            model.separatePage(of: tab.id)
        } else {
            model.select(tab.id)
        }
    }
    var body: some View {
        let selected = model.selectedTabID == tab.id
        let gmail = isShown ? model.gmailInbox(for: tab.id) : nil
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let favicon = tab.icon.map(TabIconImage.image(for:)) ?? model.favicon(for: tab)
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
            if let peek = model.peeks[tab.id] {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(theme.isDark ? Color.black : .white)
                    .frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 1.5)
                    .overlay {
                        if let favicon = peek.favicon {
                            Image(nsImage: favicon)
                                .resizable()
                                .interpolation(.high)
                                .frame(width: 16, height: 16)
                        }
                    }
                    .offset(x: 4, y: -4)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if gmail?.hasUnread(since: tab.viewedAt) == true {
                Circle().fill(Color(red: 0.918, green: 0.263, blue: 0.208))
                    .frame(width: 7, height: 7)
                    .padding(6)
                    .accessibilityLabel("Unread Gmail")
            }
        }
        .task(id: gmail.map(ObjectIdentifier.init)) {
            guard let gmail else { return }
            while !Task.isCancelled {
                await model.refreshGmail(gmail, from: tab.id)
                try? await Task.sleep(for: .seconds(60))
            }
        }
        .overlay(alignment: .topLeading) {
            if model.isRecording(tab) { RecordingDot().padding(6) }
        }
        .contentShape(shape)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        press()
                    }
                    drag?.update(
                        .tab(tab), from: .favorites, glyph: .close, at: value.location, start: value.startLocation,
                        model: model, layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    drag?.finish(model: model, layout: layout)
                }
        )
        .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
            SpaceIconPicker(selection: tab.icon) { model.setTabIcon(tab.id, to: $0) }
        }
        .onPagedHover { hovering = $0 }
        .tabPreviewAnchor(
            model: model, layout: layout, tab: tab, hovering: hovering,
            eligible: isShown && !pressed && !pickingIcon
        )
        .sidebarDragFrame { if isShown { drag?.tiles[tab.id] = $0 } }
        .platformContextMenu(isEnabled: model.library == nil && !model.coversWindow) {
            TabContextMenu(model: model, tab: tab) { Task { pickingIcon = true } }.make()
        }
    }
}

private struct FavoriteSplitTile: View {
    let model: WindowModel
    let layout: WindowLayoutController
    let splitID: UUID
    let tabs: [SidebarTab]
    let width: CGFloat
    @State private var hovering = false
    @State private var pressed = false
    @State private var pickingIcon = false
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag

    var body: some View {
        let selected = tabs.contains { $0.id == model.selectedTabID }
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let favicons = tabs.map(model.favicon(for:))
        let data = model.state.splitView(splitID)
        let size = CGSize(width: width, height: 47)
        ZStack {
            if let icon = data?.icon {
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
                    .mask {
                        ZStack(alignment: .topLeading) {
                            Rectangle()
                            ForEach(Array(SplitTileLayout.gaps(tabs.count, in: size).enumerated()), id: \.offset) {
                                _, gap in
                                Rectangle().frame(width: gap.width, height: gap.height).offset(x: gap.minX, y: gap.minY)
                                    .blendMode(.destinationOut)
                            }
                        }
                        .compositingGroup()
                    }
                    .animation(.easeOut(duration: hovering ? 0.14 : 0.1), value: hovering)
            }
            if data?.icon == nil {
                let parts = SplitTileLayout.parts(tabs.count, in: size)
                ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                    if let favicon = model.favicon(for: tab) {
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
                        model.selectSplitView(splitID)
                    }
                    drag?.update(
                        .splitView(id: splitID, tabs: tabs), from: .favorites, glyph: .close, at: value.location,
                        start: value.startLocation, model: model, layout: layout)
                }
                .onEnded { _ in
                    pressed = false
                    drag?.finish(model: model, layout: layout)
                }
        )
        .popover(isPresented: $pickingIcon, arrowEdge: .bottom) {
            SpaceIconPicker(selection: data?.icon) { model.setSplitViewIcon(splitID, to: $0) }
        }
        .onPagedHover { hovering = $0 }
        .sidebarDragFrame { drag?.tiles[splitID] = $0 }
        .contextMenu {
            Button("Share Split View…") {}.disabled(true)
            Divider()
            Button("Separate All Tabs") { model.separateAllSplitViewChildren(splitID) }
            Button("Add Tab…") {}.disabled(true)
            Button(
                model.state.splitView(splitID)?.layoutOrientation == .vertical
                    ? "Convert to Horizontal Split View" : "Convert to Vertical Split View"
            ) { model.flipSplitViewLayoutOrientation(splitID) }
            Section("Tab Options") {
                ForEach(tabs) { tab in
                    Menu(model.title(for: tab)) {
                        Button("Separate from Split View") { model.separateFromSplitView(tab.id) }
                    }
                }
            }
            Divider()
            if data?.title != nil || data?.icon != nil {
                Button("Reset Name and Icon") { model.resetSplitViewNameAndIcon(splitID) }
            }
            Button("Change Icon…") { Task { pickingIcon = true } }
            Divider()
            Button("Duplicate") { model.duplicateSplitView(splitID) }
            SplitViewMoveMenu(model: model, splitID: splitID)
            Divider()
            Button("Archive Item") { model.closeSplitView(splitID) }
        }
    }
}

private struct PeekBadge: View {
    private static let emptyFavicon = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(displayP3Red: 119 / 255, green: 118 / 255, blue: 130 / 255, alpha: 1)
                : NSColor(displayP3Red: 195 / 255, green: 194 / 255, blue: 196 / 255, alpha: 1)
        })

    let favicon: NSImage?

    var body: some View {
        Group {
            if let favicon {
                Image(nsImage: favicon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 16, height: 16)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            } else {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Self.emptyFavicon)
                    .frame(width: 14, height: 14)
            }
        }
        .frame(width: 24, height: 24)
        .background(ARCUIColor.grayA4, in: RoundedRectangle(cornerRadius: 6))
    }
}

private struct RecordingDot: View {
    var body: some View {
        Circle()
            .fill(Color.red)
            .overlay(Circle().strokeBorder(.white.opacity(0.85), lineWidth: 1.5))
            .frame(width: 8, height: 8)
            .odyToolTip("This tab is using your camera or microphone", priority: 1)
    }
}

struct TabFavicon: View {
    let model: WindowModel
    let tab: SidebarTab
    @Environment(\.theme) private var theme

    var body: some View {
        if let icon = tab.icon {
            SpaceIconGlyph(icon: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(theme.secondaryGlyph)
        } else if let icon = model.favicon(for: tab) {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            RoundedRectangle(cornerRadius: 3)
                .fill(theme.maxContrast.opacity(0.28))
                .frame(width: 14, height: 14)
        }
    }
}

private struct TabMuteButton: View {
    let isMuted: Bool
    let toggle: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: toggle) {
            Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.secondaryGlyph)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isMuted ? "Unmute" : "Mute")
    }
}

private struct ShareThisTabButton: View {
    let action: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: "rectangle.inset.filled.and.person.filled")
                .font(.system(size: 14))
                .foregroundStyle(theme.icon)
        }
        .buttonStyle(CellButtonStyle())
        .accessibilityIdentifier("shareTabButton")
        .odyToolTip("Share this tab instead", priority: 1)
    }
}

private struct TabHighlightRing: View {
    enum State {
        case developerTab
        case tabCapturing
    }

    let state: State

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: 1, dy: 1)
            let path = Path(roundedRect: rect, cornerRadius: 11)
            let count: CGFloat = rect.width < 210 ? 60 : rect.width < 346 ? 80 : 100
            let dash = (2 * rect.width + 2 * rect.height - 88 + 22 * .pi) / count
            ZStack {
                path.stroke(Color(nsColor: .systemYellow), lineWidth: 2)
                path.stroke(
                    state == .developerTab ? .black : Color(nsColor: .systemYellow),
                    style: StrokeStyle(lineWidth: 2, dash: [dash, dash])
                )
                .opacity(0.8)
            }
        }
        .allowsHitTesting(false)
    }
}

struct TabRow: View {
    enum Place {
        case sidebar
        case card
    }

    let model: WindowModel
    let layout: WindowLayoutController
    let tab: SidebarTab
    let spaceID: UUID
    var depth = 0
    var place = Place.sidebar
    @State private var hovering = false
    @State private var size = CGSize.zero
    @State private var pressed = false
    @State private var previousTabID: UUID?
    @State private var bounces = 0
    @State private var renaming = false
    @State private var renameEndingClick: TimeInterval?
    @State private var clickRenames = false
    @State private var pickingIcon = false
    @State private var picking = false
    @State private var heldMembers: [UUID] = []
    @Environment(\.theme) private var theme
    @Environment(\.sidebarDrag) private var drag
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let inCard = place == .card
        let indent = CGFloat(depth) * 16
        let pinned = model.state.isPinned(tab.id)
        let url = inCard ? nil : model.liveURL(of: tab.id)
        let developer = model.developerMode.isEnabled(for: url)
        let subtitle =
            developer
            ? url?.host(percentEncoded: true).map { $0 + (url?.port.map { ":\($0)" } ?? "") }
            : model.liveSubtitle(of: tab, at: url)
        let current = !inCard && model.selectedTabIDs[spaceID] == tab.id
        let selected = current && (spaceID != model.selectedSpaceID || model.commandBar?.destination != .newTab)
        let multiSelected =
            !inCard && !selected && spaceID == model.selectedSpaceID && model.multiSelectedItemIDs.contains(tab.id)
        let glyph: SidebarCellButton.Glyph =
            pinned && !inCard && (current || model.leftAddress(tab) != nil) ? .minus : .close
        let peek = model.peeks[tab.id]
        let dragged = !inCard && drag?.entry?.id == tab.id
        let combining = !inCard && drag?.target?.combine == tab.id
        let showsButton = hovering && !dragged && !combining
        let showsShareButton = showsButton && peek == nil && !inCard && model.canShareThisTab(tab)
        let highlight: TabHighlightRing.State? =
            if inCard {
                nil
            } else if model.isTabCapturing(tab) {
                .tabCapturing
            } else if developer && (current || model.presentedTabIDs.contains(tab.id)) {
                .developerTab
            } else {
                nil
            }
        let card = RoundedRectangle(cornerRadius: 12, style: .continuous)
        HStack(spacing: 0) {
            if model.isRecording(tab) { RecordingDot().padding(.trailing, 2) }
            TabFavicon(model: model, tab: tab)
                .frame(width: 24, height: 24)
            let audio = model.audio(of: tab.id)
            if let audio, audio.isAudible {
                TabMuteButton(isMuted: audio.isMuted) { model.toggleMuted(tab.id) }.padding(.leading, 4)
            }
            Group {
                if renaming {
                    renameField
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(inCard ? tab.displayTitle : model.title(for: tab))
                        if let subtitle {
                            Text(subtitle)
                                .font(.system(size: 11))
                                .foregroundStyle(theme.addressText)
                                .transition(.opacity.combined(with: .offset(y: -2)))
                        }
                    }
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxHeight: .infinity)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: subtitle)
                }
            }
            .font(.system(size: 14))
            .foregroundStyle(theme.foreground)
            .padding(.leading, audio?.isAudible == true ? 2 : 6)
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .padding(.trailing, showsShareButton ? 55 : showsButton || peek != nil ? 31 : 10)
        .frame(height: 36)
        .background {
            card.fill(
                selected
                    ? theme.selectedCard : multiSelected ? theme.multiSelectedCard : hovering ? theme.itemFill : .clear
            )
            .shadow(color: selected ? theme.selectedShadow : .clear, radius: 1, y: 1)
        }
        .overlay {
            if let highlight { TabHighlightRing(state: highlight) }
        }
        .opacity(combining ? 0 : 1)
        .overlay {
            if combining, let drag {
                let held = drag.memberIDs.isEmpty ? 1 : model.combinedTabIDs(drag.memberIDs, onto: tab.id).count
                SplitViewCombinePreview(model: model, tab: tab, held: held, last: drag.target?.combinesLast == true)
            }
        }
        .contentShape(card)
        .padding(.leading, indent)
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: inCard ? .local : .named(SidebarDrag.space))
                .onChanged { value in
                    if !pressed {
                        pressed = true
                        previousTabID = model.selectedTabIDs[spaceID]
                        clickRenames =
                            !inCard && selected && model.multiSelectedItemIDs.isEmpty
                            && NSApp.currentEvent?.timestamp != renameEndingClick
                        if !inCard { press() }
                    }
                    guard !inCard, !picking else { return }
                    drag?.update(
                        .tab(tab), from: pinned ? .pinned : .today, glyph: glyph, at: value.location,
                        start: value.startLocation, previous: previousTabID, members: heldMembers, model: model,
                        layout: layout)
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
                        let dragging = drag?.entry?.id == tab.id
                        drag?.finish(model: model, layout: layout)
                        if !members.isEmpty, !dragging { model.select(tab.id) }
                        if renames, members.isEmpty, !dragging { beginRename() }
                        return
                    }
                    guard CGRect(origin: .zero, size: size).contains(value.location) else { return }
                    layout.dismissSidebar()
                    model.show(tab.id)
                },
            including: renaming ? .subviews : .all
        )
        .simultaneousGesture(TapGesture(count: 2).onEnded { if !inCard { beginRename() } })
        .odyToolTip(
            inCard || renaming || dragged || combining
                ? nil
                : OdyToolTipConfiguration(
                    title: model.title(for: tab),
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
                if let peek {
                    PeekBadge(favicon: peek.favicon)
                } else if showsButton {
                    if showsShareButton { ShareThisTabButton { model.shareThisTab(tab.id) } }
                    SidebarCellButton(glyph: glyph) {
                        if glyph == .minus {
                            bounces += 1
                            model.close(tab.id)
                        } else if pinned {
                            model.archivePinned(tab.id)
                        } else {
                            model.close(tab.id)
                        }
                    }
                    .odyToolTip(
                        glyph == .minus ? "Close and Keep Pinned" : "Archive this tab",
                        shortcut: current ? model.keyBindings.state.shortcut(for: "archiveTab") : nil,
                        delay: OdyToolTipConfiguration.controlDelay,
                        priority: 1
                    )
                }
            }
            .padding(.trailing, 6)
        }
        .scaleEffect(pressed ? 0.99 : 1)
        .animation(.easeOut(duration: 0.1), value: pressed)
        .opacity(!inCard && drag?.settling == true && (drag?.stack.first?.id ?? drag?.entry?.id) == tab.id ? 0 : 1)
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
            SpaceIconPicker(selection: tab.icon) { model.setTabIcon(tab.id, to: $0) }
        }
        .frame(height: 40)
        .onPagedHover { hovering = $0 }
        .tabPreviewAnchor(
            model: model, layout: layout, tab: tab, hovering: hovering,
            eligible: pinned && !inCard && spaceID == model.selectedSpaceID && !pressed && !renaming && !pickingIcon
        )
        .sidebarDragFrame { if !inCard { drag?.rows[tab.id] = SidebarDrag.RowFrame(rect: $0, spaceID: spaceID) } }
        .onDisappear { if !inCard { drag?.rows[tab.id] = nil } }
        .onChange(of: model.renamingItemID, initial: true) { _, id in
            guard !inCard, id == tab.id, spaceID == model.selectedSpaceID else { return }
            model.renamingItemID = nil
            beginRename()
        }
        .platformContextMenu(
            isEnabled: inCard
                ? model.library != nil
                : spaceID == model.selectedSpaceID && model.library == nil && !model.coversWindow
        ) {
            TabContextMenu(model: model, tab: tab, changeIcon: { Task { pickingIcon = true } }, rename: beginRename)
                .make()
        }
    }

    private func press() {
        let event = NSApp.currentEvent
        let flags = event?.type == .leftMouseDown ? event?.modifierFlags ?? [] : NSEvent.modifierFlags
        picking = !flags.contains(.option) && (flags.contains(.command) || flags.contains(.shift))
        guard picking else {
            let members = model.multiSelectedItemIDs
            if members.contains(tab.id) { return heldMembers = members }
            return model.select(tab.id)
        }
        if flags.contains(.command) {
            model.toggleMultiSelection(tab.id)
        } else {
            model.extendMultiSelection(to: tab.id)
        }
    }

    private func beginRename() {
        renaming = true
    }

    private var renameField: some View {
        InlineRenameField(layout: layout, text: tab.displayTitle, onCommit: commitRename) { event in
            renameEndingClick = event?.timestamp
            renaming = false
        }
        .frame(height: 19)
    }

    private func commitRename(_ title: String) {
        guard renaming else { return }
        renaming = false
        if tab.customTitle != nil || title != tab.displayTitle { model.renameTab(tab.id, to: title) }
    }
}
