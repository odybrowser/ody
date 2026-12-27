import Foundation
import Observation

@MainActor
@Observable
package final class PeekLinkPreferences {
    package init() {}

    package var onShiftClick = !UserDefaults.standard.bool(forKey: "disableShiftClickToOpenLinksInModal") {
        didSet { UserDefaults.standard.set(!onShiftClick, forKey: "disableShiftClickToOpenLinksInModal") }
    }
    package var fromPinnedTabs = UserDefaults.standard.object(forKey: "modalEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(fromPinnedTabs, forKey: "modalEnabled") }
    }
}
