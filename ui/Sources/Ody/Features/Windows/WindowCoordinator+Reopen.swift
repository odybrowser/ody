import OdyIdentity

struct PendingReclose<Page> {
    let page: Page
    let key: ContentKey
    let closed: @MainActor (ContentID, ClosedPageSessionID) -> Void
}

extension WindowCoordinator {
    package func stage(_ handles: [ContentID: ClosedPageSessionID], in context: ContextID) {
        for (content, handle) in handles {
            let key = ContentKey(context: context, content: content)
            if index.contents[key] == nil { reopenHandles[key] = handle }
        }
    }

    package func keepReopenHandles(where isOpen: (ContentKey) -> Bool) {
        reopenHandles = reopenHandles.filter { isOpen($0.key) }
    }

    package func reclose(
        _ contents: [ContentID], in context: ContextID,
        closed: @escaping @MainActor (ContentID, ClosedPageSessionID) -> Void
    ) -> [ContentID: ClosedPageSessionID] {
        var unused: [ContentID: ClosedPageSessionID] = [:]
        for content in contents {
            let key = ContentKey(context: context, content: content)
            if let handle = reopenHandles.removeValue(forKey: key) {
                unused[content] = handle
                continue
            }
            guard let entry = index.contents[key], entry.phase == .live, let id = entry.page,
                closingPages[id] == nil, let page = unbind(id)
            else { continue }
            reclosing[id] = PendingReclose(page: page, key: key, closed: closed)
            page.releaseFreezeVote()
            page.requestClose()
        }
        return unused
    }

    func reclosed(_ page: PageID, with handle: ClosedPageSessionID?) {
        guard let ended = reclosing.removeValue(forKey: page), let handle else { return }
        ended.closed(ended.key.content, handle)
    }

    func recloseCancelled(_ page: PageID) {
        reclosing.removeValue(forKey: page)?.page.release()
    }
}
