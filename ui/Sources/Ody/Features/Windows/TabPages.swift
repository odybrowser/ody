import Foundation
import OdyIdentity

@MainActor
package protocol TabPages: AnyObject {
    func hasPage(for content: ContentID) -> Bool
    func isHeld(_ content: ContentID) -> Bool
    func isLive(_ content: ContentID) -> Bool
    func address(of content: ContentID) -> URL?
    func liveAddress(of content: ContentID) -> URL?
    @discardableResult
    func ensure(_ content: ContentID) -> Ensured?
    func stage(_ handles: [ContentID: ClosedPageSessionID], in context: ContextID)
    func reclose(
        _ contents: [ContentID], in context: ContextID,
        closed: @escaping @MainActor (ContentID, ClosedPageSessionID) -> Void
    ) -> [ContentID: ClosedPageSessionID]
    func ensurePresented()
    @discardableResult
    func load(_ url: URL, in content: ContentID) -> PageID?
    func loadLive(_ url: URL, in content: ContentID)
    func handOff(_ content: ContentID)
    func leave(_ content: ContentID) -> Bool
    func unbind(_ content: ContentID)
    func settlesClose(of content: ContentID) -> Bool
    func close(_ contents: [ContentID], in context: ContextID, finish: @escaping @MainActor (ClosingResult) -> Void)
    func dropEverywhere(_ content: ContentID)
    func forgetFrames(of content: ContentID)
}
