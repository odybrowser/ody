import OdyApplication
import OdyDomain
import SwiftUI

struct LegacyPageCard: View {
    let model: WindowModel
    let layout: WindowLayoutController
    let fadesCard: Bool
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(PageToolbar.key) private var showsToolbar = false

    var body: some View {
        let dark = colorScheme == .dark
        let pane = model.presentation.snapshot?.focusedPane
        let fill =
            model.placeholder == nil && model.page == nil && !model.awaitsPage
            ? Color.white.opacity(dark ? 0.1 : 0.666) : dark ? Color.black : .white
        let developer = model.placeholder == nil && model.developerMode.isEnabled(for: model.page?.url)
        let regularToolbar = showsToolbar && !developer
        let showSidebar: (() -> Void)? = model.sidebarMode == .noChrome ? { layout.setSidebarMode(.anchored) } : nil
        VStack(spacing: 0) {
            if developer, let page = model.page, let tabID = model.selectedTabID {
                DeveloperToolbar(
                    features: model.features, content: ContentID(tabID), page: page, showSidebar: showSidebar
                ) { SplitViewMenuButton(panes: model.features.panes) }
                .id(page.id)
            } else if showsToolbar {
                PageToolbar(features: model.features, showSidebar: showSidebar)
                    .id(model.page?.id)
                    .transition(.identity)
                    .opacity(model.placeholder == nil ? 1 : 0)
            }
            Group {
                if let pane {
                    PanePageView(
                        pane: pane, presentation: model.presentation, surfaces: model.paneSurfaces, alone: true,
                        attached: model.activatePresented)
                } else {
                    Color.clear
                }
            }
            .windowContentGrabber(
                hasContent: model.placeholder != nil || model.page != nil, enabled: !developer,
                barHeight: showsToolbar ? 32 : 0
            ) { [weak model] in model?.peek == nil }
        }
        .findInPage(
            model.features.find, on: model.placeholder == nil ? model.page : nil, hasTopBar: developer || showsToolbar
        )
        .toast(of: model.features.toasts, on: model.page, isContentCard: true)
        .onChange(of: regularToolbar ? model.page?.id : nil, initial: true) { _, _ in
            model.trackToolbarPage(regularToolbar)
        }
        .onDisappear { model.trackToolbarPage(false) }
        .modifier(
            PageCardStyle(
                fill: fadesCard ? .clear : fill,
                isDropTarget: model.presentation.proposal?.target == .replace(0),
                focusColor: model.theme.splitViewFocusColor(dark: dark))
        )
        .overlay(alignment: .top) {
            LoadingIndicator(isLoading: model.page?.isLoading == true).offset(y: -7)
        }
    }
}
