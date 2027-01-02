import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import SwiftUI

struct BrowserWindowView: View {
    let scope: WindowScope
    let layout: WindowLayoutController
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let backdrop = layout.backgroundThemes
        let theme = layout.chromeTheme
        let background = backdrop.base.background[colorScheme]
        let next = backdrop.blend.map { (background: $0.theme.background[colorScheme], progress: Double($0.progress)) }
        let appearance = theme.background[colorScheme].contentOverBackgroundAppearance
        let presentation = layout.sidebarPresentation
        let locked = presentation == .locked
        let progress = layout.libraryProgress
        let section = scope.library.section ?? scope.library.last
        let libraryWidth = layout.libraryWidth(for: section)
        let lead = locked ? layout.sidebarWidth : 10
        let hiddenOffset = -(layout.sidebarWidth + 10)
        let features = scope.features
        ZStack(alignment: .topLeading) {
            WindowDragRegion()
            SidebarDocking(locked: locked) { floats in
                FloatingSidebarBackgroundView(
                    background: background, next: next, windowSize: layout.size, isFloating: !locked, isPanel: floats
                ) {
                    SidebarView(
                        features: features, sidebar: scope.sidebar, chrome: scope.rowChrome,
                        library: scope.libraryModel, layout: layout, address: scope.sidebarAddress
                    )
                    .sidebarDragFrame { scope.drag.sidebarArea = $0 }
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
                    library: scope.libraryModel, section: section, width: libraryWidth,
                    favicon: { [favicons = scope.app.favicons] in favicons.image(for: ContentID($0)) },
                    visitIcon: { [history = scope.hosts.library] in await history?.icon(forVisitTo: $0) }
                ) {
                    SpaceManagementSpacesPage(
                        features: features, sidebar: scope.sidebar, chrome: scope.rowChrome, layout: layout,
                        progress: progress, pageInset: lead)
                }
                .environment(\.sidebarToolTips, true)
                .environment(\.colorScheme, appearance.colorScheme)
                .offset(x: -libraryWidth * (1 - progress))
                .allowsHitTesting(scope.library.section != nil)
                .zIndex(1)
            }
            let cardSize = CGSize(width: layout.size.width - lead - 10, height: layout.size.height - 20)
            WindowPageArea(scope: scope, layout: layout, fadesCard: fadesCard)
                .sidebarDragFrame { scope.drag.pageArea = $0 }
                .scaleEffect(
                    x: fadesCard ? 1 - 18 / max(cardSize.width, 18) : 1,
                    y: fadesCard ? 1 - 18 / max(cardSize.height, 18) : 1
                )
                .animation(nil, value: scope.selection.current)
                .animation(fadesCard ? PeekTransition.collapse : PeekTransition.expansion, value: fadesCard)
                .opacity(fadesCard ? 0.3 : 1)
                .padding([.top, .trailing, .bottom], 10)
                .padding(.leading, lead)
                .offset(x: (libraryWidth - lead) * progress)
                .zIndex(2)
            if let peek = scope.peeks.front {
                let overPage = !scope.library.showsArchive
                PeekView(
                    features: features, page: peek, swipe: layout.peekSwipe,
                    sidebarWidth: overPage && locked ? layout.sidebarWidth : 0,
                    treatment: scope.kind == .little ? .little : .peek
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
        .onDrop(of: [.url], delegate: SidebarLinkDrop(drag: scope.drag))
        .coordinateSpace(.named(SidebarDrag.space))
        .overlay(alignment: .topLeading) {
            SidebarDragLayer(chrome: scope.rowChrome, drag: scope.drag)
                .environment(\.colorScheme, appearance.colorScheme)
        }
        .modifier(WindowOverlays(scope: scope, layout: layout, theme: theme, locked: locked))
        .background { WindowSurface(background: background, next: next) }
        .environment(
            \.theme, Theme(palette: theme.semanticColorPalette[appearance.colorScheme], appearance: appearance)
        )
        .environment(\.windowColorScheme, colorScheme)
        .environment(\.windowTheme, theme)
        .environment(\.pageHosts, scope.app.pageHosts)
        .environment(\.sidebarDrag, scope.drag)
        .environment(\.holdsHover, layout.holdsHover)
        .environment(\.odyToolTipPalette, .space(theme.semanticColorPalette[colorScheme]))
        .ignoresSafeArea()
        .animation(WindowLayoutController.lockAnimation, value: locked)
    }

    private var fadesCard: Bool {
        scope.peeks.front.map { scope.features.peekTransition.isOpen($0.id) } == true && !scope.library.showsArchive
    }
}
