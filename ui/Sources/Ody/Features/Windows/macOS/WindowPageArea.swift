import ODK
import OdyApplication
import OdyIdentity
import SwiftUI

struct WindowPageArea: View {
    let scope: WindowScope
    let layout: WindowLayoutController
    let fadesCard: Bool

    var body: some View {
        if scope.presentation.slots.count > 1 {
            SplitPanesView(presentation: scope.presentation) { pane, frame in
                WindowPaneView(scope: scope, pane: pane, frame: frame)
            } pending: {
                SplitViewContentPlaceholderView(
                    navigation: scope.features.navigation, keyBindings: scope.app.keyBindings,
                    commandBar: scope.features.commandBar)
            }
        } else {
            WindowPageCard(scope: scope, layout: layout, fadesCard: fadesCard)
        }
    }
}

struct WindowPageCard: View {
    let scope: WindowScope
    let layout: WindowLayoutController
    let fadesCard: Bool
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(PageToolbar.key) private var showsToolbar = false

    var body: some View {
        let features = scope.features
        let dark = colorScheme == .dark
        let pane = scope.presentation.snapshot?.focusedPane
        let page = scope.pages.shown
        let placeholder = scope.selection.current.flatMap(scope.pages.placeholder)
        let fill =
            placeholder == nil && page == nil && !scope.restored.awaitsPage
            ? Color.white.opacity(dark ? 0.1 : 0.666) : dark ? Color.black : .white
        let developer = placeholder == nil && scope.app.developerMode.isEnabled(for: page?.url)
        let regularToolbar = showsToolbar && !developer
        let showSidebar: (() -> Void)? = scope.chrome.mode == .noChrome ? { layout.setSidebarMode(.anchored) } : nil
        VStack(spacing: 0) {
            if developer, let page, let content = scope.selection.current {
                DeveloperToolbar(features: features, content: content, page: page, showSidebar: showSidebar) {
                    SplitViewMenuButton(panes: features.panes)
                }
                .id(page.id)
            } else if showsToolbar {
                PageToolbar(features: features, showSidebar: showSidebar)
                    .id(page?.id)
                    .transition(.identity)
                    .opacity(placeholder == nil ? 1 : 0)
            }
            Group {
                if let pane {
                    PanePageView(
                        pane: pane, presentation: scope.presentation, surfaces: scope.paneSurfaces, alone: true,
                        attached: { features.focus.request(.hostAttached, page: PageID($0.id)) })
                } else {
                    Color.clear
                }
            }
            .windowContentGrabber(
                hasContent: placeholder != nil || page != nil, enabled: !developer, barHeight: showsToolbar ? 32 : 0
            ) { [weak scope] in scope?.peeks.front == nil }
        }
        .findInPage(features.find, on: placeholder == nil ? page : nil, hasTopBar: developer || showsToolbar)
        .toast(of: features.toasts, on: page, isContentCard: true)
        .onChange(of: regularToolbar ? page?.id : nil, initial: true) { _, _ in
            scope.toolbars.trackWindow(regularToolbar)
        }
        .onDisappear { scope.toolbars.trackWindow(false) }
        .modifier(
            PageCardStyle(
                fill: fadesCard ? .clear : fill,
                isDropTarget: scope.presentation.proposal?.target == .replace(0),
                focusColor: scope.theme.splitViewFocusColor(dark: dark))
        )
        .overlay(alignment: .top) {
            LoadingIndicator(isLoading: page?.isLoading == true).offset(y: -7)
        }
    }
}

struct WindowPaneView: View {
    let scope: WindowScope
    let pane: PresentedPane
    let frame: PaneFrame
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        let features = scope.features
        let page = scope.pages.contents[pane.content]
        let placeholder = scope.pages.placeholder(for: pane.content)
        let split = frame.inSplit ? scope.presentation.snapshot?.tab : nil
        let developer = frame.inSplit && placeholder == nil && scope.app.developerMode.isEnabled(for: page?.url)
        let barHeight: CGFloat = !frame.inSplit ? 0 : developer ? 40 : 32
        VStack(spacing: 0) {
            if frame.inSplit {
                ContentPanelTopBar(
                    features: features, content: pane.content, split: split, isFocused: frame.isFocused,
                    developer: developer, width: frame.width
                )
                .id(page?.id)
                .zIndex(1)
            }
            PaneContentArea(frame: frame, barHeight: barHeight) {
                PanePageView(
                    pane: pane, presentation: scope.presentation, surfaces: scope.paneSurfaces,
                    attached: { features.focus.request(.hostAttached, page: PageID($0.id)) })
            }
            .windowContentGrabber(
                hasContent: page != nil || placeholder != nil, enabled: !developer, barHeight: barHeight
            ) { [weak scope] in scope?.peeks.front == nil }
        }
        .findInPage(features.find, on: placeholder == nil ? page : nil, hasTopBar: frame.inSplit)
        .toast(of: features.toasts, on: page)
        .modifier(PaneCardStyle(frame: frame, focusColor: scope.theme.splitViewFocusColor(dark: colorScheme == .dark)))
        .onChange(of: developer ? nil : page?.id, initial: true) { _, _ in
            scope.toolbars.trackPane(pane.content, isShown: !developer)
        }
        .onDisappear { scope.toolbars.trackPane(pane.content, isShown: false) }
    }
}
