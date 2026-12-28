import Foundation
import OdyIdentity

package enum PageAction: Hashable, Sendable {
    case back, forward, reload, reloadBypassingCache, clearCookiesAndRefresh, stop, save, print, cast
}

package enum FindStep: Hashable, Sendable { case current, forward, backward }

@MainActor
package protocol NavigationTarget {
    var page: PageID { get }
    var address: URL? { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    var isLoading: Bool { get }
    var canCast: Bool { get }
    var selectedText: String { get }
    var zoomFactor: Float { get }
    var isScaled: Bool { get }

    func perform(_ action: PageAction)
    func load(_ address: URL)
    func setZoomFactor(_ factor: Float)
    func resetZoom()
    func find(_ text: String, step: FindStep, selectingMatch: Bool)
    func stopFinding()
    func takeKeyboard()
}
