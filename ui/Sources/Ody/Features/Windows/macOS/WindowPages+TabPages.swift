import Foundation
import ODK
import OdyApplication
import OdyIdentity

extension WindowPages: TabPages {
    func hasPage(for content: ContentID) -> Bool { contents[content] != nil }

    func isLive(_ content: ContentID) -> Bool { live(content) != nil }

    func address(of content: ContentID) -> URL? { contents[content]?.url }

    func liveAddress(of content: ContentID) -> URL? { live(content)?.url }

    @discardableResult
    func load(_ url: URL, in content: ContentID) -> PageID? {
        guard let page = contents[content] else { return nil }
        page.load(url)
        return PageID(page.id)
    }

    func loadLive(_ url: URL, in content: ContentID) {
        live(content)?.load(url)
    }

    func unbind(_ content: ContentID) {
        release(content)
    }

    func stage(_ handles: [ContentID: ClosedPageSessionID], in context: ContextID) {
        runtime.stage(handles, in: context)
    }

    func reclose(
        _ contents: [ContentID], in context: ContextID,
        closed: @escaping @MainActor (ContentID, ClosedPageSessionID) -> Void
    ) -> [ContentID: ClosedPageSessionID] {
        runtime.reclose(contents, in: context, closed: closed)
    }

    func settlesClose(of content: ContentID) -> Bool {
        contents[content].map { runtime.settlesClose(of: PageID($0.id)) } ?? false
    }

    func close(_ contents: [ContentID], in context: ContextID, finish: @escaping @MainActor (ClosingResult) -> Void) {
        runtime.close(contents, in: context, finish: finish)
    }

    func dropEverywhere(_ content: ContentID) {
        for peer in peers() { peer.drop([content]) }
    }

    func forgetFrames(of content: ContentID) {
        for peer in peers() { peer.placeholders[content] = nil }
    }
}
