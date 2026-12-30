import AppKit
import OdyAnalytics
import OdyApplication
import OdyIdentity

@MainActor
final class WindowUsage {
    private unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    var isCounted: Bool {
        scope.kind == .regular && NSApplication.shared.isActive && scope.window?.isKeyWindow == true
    }

    func note(_ signal: UsageSignal?) {
        guard let signal, isCounted else { return }
        let analytics = scope.app.analytics
        switch signal {
        case .activity:
            analytics.activity(
                inSpace: scope.selection.shownSpace.rawValue.uuidString,
                spaces: scope.app.stores.directory.references.count)
        case .feature(let feature): analytics.feature(feature)
        case .spaceCreated(let source): analytics.spaceCreated(source)
        }
    }

    func selected(_ content: ContentID) {
        guard isCounted else { return }
        if scope.records.isFavorite(content) {
            note(.feature(.favorites))
        } else if scope.records.keepsAddress(content) {
            note(.feature(.pinnedTabs))
        }
        note(.activity)
    }
}
