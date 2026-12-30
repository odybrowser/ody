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

    func performing(_ trigger: UsageTrigger?, _ action: () -> Void) {
        guard let trigger, isCounted else { return action() }
        let shown = scope.selection.current
        let space = scope.selection.shownSpace
        action()
        switch trigger {
        case .shows:
            guard let current = scope.selection.current, current != shown else { return }
            if scope.records.isFavorite(current) {
                note(.feature(.favorites))
            } else if scope.records.keepsAddress(current) {
                note(.feature(.pinnedTabs))
            }
            note(.activity)
        case .navigates: note(.activity)
        case .switchesSpace: if scope.selection.shownSpace != space { note(.feature(.spaces)) }
        case .uses(let feature): note(.feature(feature))
        }
    }
}
