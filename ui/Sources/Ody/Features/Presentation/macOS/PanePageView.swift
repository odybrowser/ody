import AppKit
import ODK
import OdyApplication
import OdyIdentity
import SwiftUI

@MainActor
protocol PaneSurfaces: AnyObject {
    func page(_ id: PageID, showing content: ContentID) -> (any Page)?
    func placeholder(for content: ContentID) -> NSImage?
}

struct PanePageView: View {
    let pane: PresentedPane
    let presentation: WindowPresentation
    let surfaces: any PaneSurfaces
    var alone = false
    var attached: (any Page) -> Void = { _ in }

    var body: some View {
        if let id = pane.availability.page, let page = surfaces.page(id, showing: pane.content) {
            PageContentView(
                page: page,
                request: PageHostRequest(
                    page: id, window: presentation.window, pane: pane.id, generation: presentation.generation),
                isWanted: { [presentation, pane, alone] in presentation.hosts(id, in: pane.id, alone: alone) },
                attached: { attached(page) }
            )
            .pageRootBackground(page)
        } else if let image = surfaces.placeholder(for: pane.content) {
            PlaceholderView(image: image)
        } else {
            Color.clear
        }
    }
}
