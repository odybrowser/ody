import OdyApplication
import SwiftUI

struct LegacyPaneView: View {
    let model: WindowModel
    let pane: PresentedPane
    let frame: PaneFrame
    @Environment(\.windowColorScheme) private var colorScheme

    var body: some View {
        let tabID = pane.content.rawValue
        let page = model.pages[tabID]
        let splitID = frame.inSplit ? model.presentation.snapshot?.tab.rawValue : nil
        let developer =
            frame.inSplit && model.placeholder(for: tabID) == nil && model.developerMode.isEnabled(for: page?.url)
        let barHeight: CGFloat = !frame.inSplit ? 0 : developer ? 40 : 32
        VStack(spacing: 0) {
            if frame.inSplit {
                ContentPanelTopBar(
                    model: model, tabID: tabID, splitID: splitID, isFocused: frame.isFocused, developer: developer,
                    width: frame.width
                )
                .id(page?.id)
                .zIndex(1)
            }
            PaneContentArea(frame: frame, barHeight: barHeight) {
                PanePageView(
                    pane: pane, presentation: model.presentation, surfaces: model.paneSurfaces,
                    attached: model.activatePresented)
            }
            .windowContentGrabber(
                model: model, hasContent: page != nil || model.placeholder(for: tabID) != nil,
                enabled: !developer, barHeight: barHeight
            )
        }
        .findInPage(
            model.features.find, on: model.placeholder(for: tabID) == nil ? page : nil, hasTopBar: frame.inSplit
        )
        .toast(of: model, on: page)
        .modifier(PaneCardStyle(frame: frame, focusColor: model.splitViewFocusColor(dark: colorScheme == .dark)))
        .onChange(of: developer ? nil : page?.id, initial: true) { _, _ in
            model.trackPaneToolbarPage(tabID, shown: !developer)
        }
        .onDisappear { model.trackPaneToolbarPage(tabID, shown: false) }
    }
}
