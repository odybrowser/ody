import OdyApplication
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
        VStack(spacing: 0) {
            if developer, let page = model.page, let tabID = model.selectedTabID {
                DeveloperToolbar(
                    model: model, tabID: tabID, page: page,
                    showSidebar: model.sidebarMode == .noChrome ? { layout.setSidebarMode(.anchored) } : nil
                ) { SplitViewMenuButton(model: model) }
                .id(page.id)
            } else if showsToolbar {
                PageToolbar(model: model, layout: layout)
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
                model: model, hasContent: model.placeholder != nil || model.page != nil, enabled: !developer,
                barHeight: showsToolbar ? 32 : 0
            )
        }
        .findInPage(
            model.features.find, on: model.placeholder == nil ? model.page : nil, hasTopBar: developer || showsToolbar
        )
        .toast(of: model, on: model.page, isContentCard: true)
        .onChange(of: regularToolbar ? model.page?.id : nil, initial: true) { _, _ in
            model.trackToolbarPage(regularToolbar)
        }
        .onDisappear { model.trackToolbarPage(false) }
        .modifier(
            PageCardStyle(
                fill: fadesCard ? .clear : fill,
                isDropTarget: model.presentation.proposal?.target == .replace(0),
                focusColor: model.splitViewFocusColor(dark: dark))
        )
        .overlay(alignment: .top) {
            LoadingIndicator(isLoading: model.page?.isLoading == true).offset(y: -7)
        }
    }
}
