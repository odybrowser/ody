import ODK
import SwiftUI

struct BrowserWindowView: View {
    let model: WindowModel
    let layout: WindowLayoutController
    @Environment(\.colorScheme) private var colorScheme
    @State private var sidebarDrag = SidebarDrag()

    var body: some View {
        let backdrop = layout.backgroundThemes
        let theme = layout.chromeTheme
        let background = backdrop.base.background[colorScheme]
        let next = backdrop.blend.map { (background: $0.theme.background[colorScheme], progress: Double($0.progress)) }
        let appearance = theme.background[colorScheme].contentOverBackgroundAppearance
        let presentation = layout.sidebarPresentation
        let locked = presentation == .locked
        let progress = layout.libraryProgress
        let section = model.library ?? model.lastLibrarySection
        let libraryWidth = layout.libraryWidth(for: section)
        let lead = locked ? layout.sidebarWidth : 10
        let hiddenOffset = -(layout.sidebarWidth + 10)
        ZStack(alignment: .topLeading) {
            WindowDragRegion()
            SidebarDocking(locked: locked) { floats in
                FloatingSidebarBackgroundView(
                    background: background, next: next, windowSize: layout.size, isFloating: !locked, isPanel: floats
                ) {
                    SidebarView(model: model, layout: layout)
                        .sidebarDragFrame { sidebarDrag.sidebarArea = $0 }
                        .environment(\.sidebarToolTips, true)
                        .environment(\.colorScheme, appearance.colorScheme)
                }
                .modifier(SidebarHomeTransition(progress: floats ? 0 : min(progress, 1)))
                .offset(x: presentation == .hidden ? hiddenOffset : floats ? hiddenOffset * min(progress, 1) : 0)
                .allowsHitTesting(progress == 0)
                .zIndex(floats ? 3 : 0)
            }
            if progress > 0 {
                LibraryView(
                    library: model.libraryModel, section: section, width: libraryWidth, favicon: model.savedFavicon
                ) {
                    SpaceManagementSpacesPage(model: model, layout: layout, progress: progress, pageInset: lead)
                }
                .environment(\.sidebarToolTips, true)
                .environment(\.colorScheme, appearance.colorScheme)
                .offset(x: -libraryWidth * (1 - progress))
                .allowsHitTesting(model.library != nil)
                .zIndex(1)
            }
            let cardSize = CGSize(width: layout.size.width - lead - 10, height: layout.size.height - 20)
            content
                .sidebarDragFrame { sidebarDrag.pageArea = $0 }
                .scaleEffect(
                    x: fadesCard ? 1 - 18 / max(cardSize.width, 18) : 1,
                    y: fadesCard ? 1 - 18 / max(cardSize.height, 18) : 1
                )
                .animation(nil, value: model.selectedTabID)
                .animation(fadesCard ? PeekTransition.collapse : PeekTransition.expansion, value: fadesCard)
                .opacity(fadesCard ? 0.3 : 1)
                .padding([.top, .trailing, .bottom], 10)
                .padding(.leading, lead)
                .offset(x: (libraryWidth - lead) * progress)
                .zIndex(2)
            if let peek = model.peek {
                let overPage = !model.showingArchive
                PeekView(
                    model: model, page: peek, swipe: layout.peekSwipe,
                    sidebarWidth: overPage && locked ? layout.sidebarWidth : 0
                )
                .offset(x: overPage ? (libraryWidth - lead) * progress : 0)
                .zIndex(overPage ? 2.5 : 5)
            }
            if progress == 0 {
                SidebarResizeRegion(layout: layout)
                    .frame(width: 8)
                    .padding(.vertical, 11)
                    .offset(
                        x: (presentation == .hidden ? hiddenOffset : 0) + layout.sidebarWidth
                            + (locked ? 0 : WindowLayoutController.floatingInset) - 4
                    )
                    .zIndex(4)
            }
        }
        .onDrop(of: [.url], delegate: SidebarLinkDrop(model: model, drag: sidebarDrag))
        .coordinateSpace(.named(SidebarDrag.space))
        .overlay(alignment: .topLeading) {
            SidebarDragLayer(model: model, drag: sidebarDrag)
                .environment(\.colorScheme, appearance.colorScheme)
        }
        .overlay(alignment: .topLeading) {
            if let preview = layout.sidebarPreview {
                if model.previewPreferences.folders, let folder = model.state.tree.folder(preview.id) {
                    FolderPreviewView(model: model, layout: layout, folder: folder, anchor: preview.anchor)
                        .id(folder.id)
                } else if let calendar = model.calendarPreview(for: preview.id) {
                    CalendarPreviewView(
                        model: model, layout: layout, tabID: preview.id, schedule: calendar.schedule,
                        site: calendar.site, anchor: preview.anchor
                    )
                    .id(preview.id)
                } else if let schedule = model.outlookCalendar(for: preview.id) {
                    CalendarPreviewView(
                        model: model, layout: layout, tabID: preview.id, schedule: schedule, anchor: preview.anchor
                    )
                    .id(preview.id)
                } else if let inbox = model.gmailInbox(for: preview.id) {
                    MailPreviewView(
                        model: model, layout: layout, tabID: preview.id, state: inbox.state,
                        compose: inbox.account.compose,
                        navigate: { model.openGmail($0, from: preview.id, inbox: inbox) },
                        anchor: preview.anchor
                    )
                    .task(id: ObjectIdentifier(inbox)) { await model.refreshGmail(inbox, from: preview.id) }
                    .id(preview.id)
                } else if let inbox = model.outlookInbox(for: preview.id) {
                    MailPreviewView(
                        model: model, layout: layout, tabID: preview.id, state: inbox.state,
                        compose: OutlookMailbox.compose,
                        navigate: { model.openOutlook($0, from: preview.id, inbox: inbox) },
                        connect: { model.signInToOutlook(from: preview.id, target: inbox) },
                        disconnect: inbox.connected ? { inbox.disconnect() } : nil, anchor: preview.anchor
                    )
                    .task(id: ObjectIdentifier(inbox)) { await inbox.refresh() }
                    .id(preview.id)
                } else if let site = model.recentPagesSite(for: preview.id) {
                    RecentPagesPreviewView(
                        model: model, layout: layout, tabID: preview.id, site: site, anchor: preview.anchor
                    )
                    .id(preview.id)
                }
            }
        }
        .background { WindowSurface(background: background, next: next) }
        .windowToast(of: model)
        .overlay {
            if let bar = model.commandBar {
                CommandBarView(
                    model: model, bar: bar, themeFocus: theme.semanticColorPalette[colorScheme].focus.color,
                    sidebarWidth: locked
                        ? layout.sidebarWidth
                        : presentation == .floating ? layout.sidebarWidth + WindowLayoutController.floatingInset : 0
                )
                .id(ObjectIdentifier(bar))
            }
        }
        .overlay {
            if let dialog = model.dialog {
                DialogView(model: model, dialog: dialog).id(ObjectIdentifier(dialog))
            }
        }
        .overlay {
            if let request = model.extensionRequest {
                ExtensionRequestView(model: model, request: request).id(ObjectIdentifier(request))
            }
        }
        .onChange(of: model.selectedTabID) { layout.dismissSidebarPreview() }
        .onChange(of: model.selectedSpaceID) { layout.dismissSidebarPreview() }
        .onChange(of: model.shownProfileID) { layout.dismissSidebarPreview() }
        .onChange(of: model.page?.id) { _, _ in
            DispatchQueue.main.async {
                guard let page = model.page, model.dialog == nil, model.extensionRequest == nil,
                    model.commandBar == nil, layout.sidebarPreview == nil
                else { return }
                (model.peek ?? page).activate()
            }
        }
        .onChange(of: model.dialog == nil && model.extensionRequest == nil) { _, none in
            if none, model.commandBar == nil { model.frontPage?.activate() }
        }
        .environment(
            \.theme, Theme(palette: theme.semanticColorPalette[appearance.colorScheme], appearance: appearance)
        )
        .environment(\.windowColorScheme, colorScheme)
        .environment(\.windowTheme, theme)
        .environment(\.pageHosts, model.pageHosts)
        .environment(\.sidebarDrag, sidebarDrag)
        .environment(\.holdsHover, layout.holdsHover)
        .environment(\.odyToolTipPalette, .space(theme.semanticColorPalette[colorScheme]))
        .ignoresSafeArea()
        .animation(WindowLayoutController.lockAnimation, value: locked)
    }

    private var fadesCard: Bool {
        model.peek.map { model.peekTransition.isOpen($0.id) } == true && !model.showingArchive
    }

    @ViewBuilder private var content: some View {
        if model.presentation.slots.count > 1 {
            SplitPanesView(presentation: model.presentation) { pane, frame in
                LegacyPaneView(model: model, pane: pane, frame: frame)
            } pending: {
                SplitViewContentPlaceholderView(model: model)
            }
        } else {
            LegacyPageCard(model: model, layout: layout, fadesCard: fadesCard)
        }
    }
}

private struct SidebarDocking<Content: View>: View, Animatable {
    private let locked: Bool
    private let content: (_ isPanel: Bool) -> Content
    var animatableData: CGFloat

    init(locked: Bool, @ViewBuilder content: @escaping (_ isPanel: Bool) -> Content) {
        self.locked = locked
        self.content = content
        animatableData = locked ? 1 : 0
    }

    var body: some View { content(!locked || animatableData < 1) }
}

private struct SidebarHomeTransition: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        let scale = 1 - 0.1 * progress
        content
            .scaleEffect(scale)
            .offset(x: 26 * progress * scale)
            .opacity(max(0, 1 - 2 * progress))
    }
}
