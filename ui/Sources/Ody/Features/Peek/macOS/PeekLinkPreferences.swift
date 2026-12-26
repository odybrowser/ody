import Foundation
import Observation

@MainActor
@Observable
final class PeekLinkPreferences {
    var onShiftClick = !UserDefaults.standard.bool(forKey: "disableShiftClickToOpenLinksInModal") {
        didSet { UserDefaults.standard.set(!onShiftClick, forKey: "disableShiftClickToOpenLinksInModal") }
    }
    var fromPinnedTabs = UserDefaults.standard.object(forKey: "modalEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(fromPinnedTabs, forKey: "modalEnabled") }
    }
}
