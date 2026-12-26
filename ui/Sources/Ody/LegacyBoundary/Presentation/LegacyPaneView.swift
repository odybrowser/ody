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
        let split = frame.inSplit ? model.presentation.snapshot?.tab : nil
        let developer =
            frame.inSplit && model.placeholder(for: tabID) == nil && model.developerMode.isEnabled(for: page?.url)
        let barHeight: CGFloat = !frame.inSplit ? 0 : developer ? 40 : 32
        VStack(spacing: 0) {
            if frame.inSplit {
                ContentPanelTopBar(
                    features: model.features, content: pane.content, split: split, isFocused: frame.isFocused,
                    developer: developer, width: frame.width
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
                hasContent: page != nil || model.placeholder(for: tabID) != nil, enabled: !developer,
                barHeight: barHeight
            ) { [weak model] in model?.peek == nil }
        }
        .findInPage(
            model.features.find, on: model.placeholder(for: tabID) == nil ? page : nil, hasTopBar: frame.inSplit
        )
        .toast(of: model.features.toasts, on: page)
        .modifier(PaneCardStyle(frame: frame, focusColor: model.theme.splitViewFocusColor(dark: colorScheme == .dark)))
        .onChange(of: developer ? nil : page?.id, initial: true) { _, _ in
            model.trackPaneToolbarPage(tabID, shown: !developer)
        }
        .onDisappear { model.trackPaneToolbarPage(tabID, shown: false) }
    }
}
