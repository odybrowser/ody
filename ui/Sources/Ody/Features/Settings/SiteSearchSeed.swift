import Foundation

package enum SiteSearchSeed {
    private static let seededKey = "seededPopularSiteSearches"

    package static func once(listsEveryProfile: Bool, seed: () -> Void) {
        guard listsEveryProfile, !UserDefaults.standard.bool(forKey: seededKey) else { return }
        seed()
        UserDefaults.standard.set(true, forKey: seededKey)
    }
}
