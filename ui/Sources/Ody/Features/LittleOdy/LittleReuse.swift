import Foundation

package struct LittleShownPage: Equatable, Sendable {
    package var entryURL: URL?
    package var pageURL: URL?
    package var canGoBack: Bool
    package var wasOpenedByATab: Bool

    package init(entryURL: URL?, pageURL: URL?, canGoBack: Bool, wasOpenedByATab: Bool) {
        self.entryURL = entryURL
        self.pageURL = pageURL
        self.canGoBack = canGoBack
        self.wasOpenedByATab = wasOpenedByATab
    }

    package func isReused(for url: URL) -> Bool {
        entryURL == url && pageURL?.host() == url.host() && !canGoBack && !wasOpenedByATab
    }
}

package enum LittleTip {
    package static let showings = 2

    package static func isDue(for entryPoint: LittleBrowserEntryPoint, isShown: Bool, count: Int) -> Bool {
        entryPoint.showsTip && !isShown && count < showings
    }
}
