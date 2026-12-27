import Foundation
import OdyIdentity

@MainActor
package final class StoreSidebarCommands {
    private let window: WindowID
    private let stores: ContextStores
    package var shownSpace: () -> SpaceID? = { nil }
    package var shownTab: () -> TabID? = { nil }
    package var show: (ContentID) -> Void = { _ in }
    package var awaitPane: (PendingPane) -> Void = { _ in }

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package func plan(in space: SpaceID?) -> SidebarDropPlan? {
        guard let space, let store = stores.store(owning: space) else { return nil }
        return SidebarDropPlan(store: store, window: window, shown: shownTab())
    }

    package func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool {
        guard let plan = plan(in: shownSpace()), let steps = plan.steps(for: grab, at: placement),
            (try? plan.store.commit(steps.edits)) != nil
        else { return false }
        steps.shows.map(show)
        steps.awaits.map(awaitPane)
        return true
    }
}
