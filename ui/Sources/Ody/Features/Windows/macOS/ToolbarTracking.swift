import ODK
import OdyIdentity

@MainActor
final class ToolbarTracking {
    enum Bar: Hashable {
        case window
        case peek
        case pane(ContentID)
    }

    private struct Owner: Hashable {
        let window: WindowID
        let bar: Bar
    }

    private unowned let scope: WindowScope
    private var shown: [any Page] = []

    init(scope: WindowScope) {
        self.scope = scope
    }

    func track(_ page: (any Page)?, for bar: Bar) {
        scope.app.topBarColors.setTrackedPage(page, for: Owner(window: scope.id, bar: bar))
    }

    func trackWindow(_ isShown: Bool) { track(isShown ? scope.pages.shown : nil, for: .window) }

    func trackPane(_ content: ContentID, isShown: Bool) {
        track(isShown ? scope.pages.contents[content] : nil, for: .pane(content))
    }

    func presentationChanged(_ pages: [any Page]) {
        let left = shown.filter { old in !pages.contains { $0.id == old.id } }
        let joined = pages.filter { page in !shown.contains { $0.id == page.id } }
        shown = pages
        (left + joined).forEach(scope.features.media.presentationChanged)
        joined.forEach { $0.startObservingThumbnails() }
    }
}
