import Foundation
import OdyIdentity

@MainActor
package protocol LivePage: AnyObject {
    var id: PageID { get }
    var addresses: [URL] { get }
    func move(to window: WindowID) -> Bool
    func requestClose()
    func release()
    var lifecycle: LiveLifecycle { get }
    var holdsFreezeVote: Bool { get }
    func requestsInFlight() async -> Int?
    func discard() -> LifecycleAnswer
    func voteToFreeze() -> LifecycleAnswer
    func releaseFreezeVote()
}

package struct MadePage<Page> {
    package let page: Page
    package let restored: Bool

    package init(page: Page, restored: Bool) {
        self.page = page
        self.restored = restored
    }
}

package enum PageSignal: Equatable, Sendable {
    case closed(ClosedPageSessionID?)
    case closeCancelled
    case moved(WindowID)
    case input
    case other
}

@MainActor
package protocol LiveEngine: AnyObject {
    associatedtype Page: LivePage
    associatedtype Browser
    associatedtype BrowserClaim
    associatedtype BrowserEvent
    associatedtype PageEvent

    func openBrowser(
        for window: WindowID, kind: WindowKind, in context: ContextID, claiming claim: BrowserClaim?
    ) -> Browser
    func events(of browser: Browser) -> AsyncStream<BrowserEvent>
    func makePage(
        for window: WindowID, in context: ContextID, restoring handle: ClosedPageSessionID?
    ) async -> MadePage<Page>?
    func events(of page: Page) -> AsyncStream<PageEvent>
    func signal(of event: PageEvent, from page: Page) -> PageSignal
    func began(_ page: Page)
    func ended(_ page: PageID)
    func intercepts(_ event: PageEvent, from page: Page) -> Bool
    func unclaimed(_ event: PageEvent, from page: Page)
    func askToLeave(_ windows: [WindowID]) async -> Bool
    func cancelLeave(_ windows: [WindowID])
    func closeWindow(_ window: WindowID)
}
