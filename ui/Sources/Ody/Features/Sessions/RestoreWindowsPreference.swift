import Foundation
import OdyUpdates

package enum RestoreWindowsPreference {
    package static let key = "arc_quitAlwaysKeepsWindows"
    package static let throughAppKitKey = "restoresWindowsThroughAppKit"
    private static let systemKey = "NSQuitAlwaysKeepsWindows"

    package static func registerAtLaunch() {
        let defaults = UserDefaults.standard
        let existed = defaults.object(forKey: key) != nil
        defaults.register(defaults: [key: true, systemKey: true])
        if !existed { defaults.set(defaults.bool(forKey: systemKey), forKey: key) }
        defaults.set(true, forKey: systemKey)
    }

    package static var restoresLastSession: Bool {
        let defaults = UserDefaults.standard
        return !defaults.bool(forKey: "ApplePersistenceIgnoreState")
            && (defaults.bool(forKey: key) || SoftwareUpdate.launchFollowsAutomaticUpdate)
    }
}
