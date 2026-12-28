import OdyIdentity

struct PendingReclose<Page> {
    let page: Page
    let key: ContentKey
    let closed: @MainActor (ContentID, ClosedPageSessionID) -> Void
    var lost: @MainActor () -> Void = {}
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

    func abandon(
        _ made: MadePage<Engine.Page>?, for key: ContentKey, restoring handle: ClosedPageSessionID?,
        madeFor window: WindowID
    ) {
        guard let handle else {
            made?.page.release()
            return
        }
        guard let made else { return settle(handle, for: key, backTo: window) }
        guard made.restored, index.pages[made.page.id] == nil else {
            made.page.release()
            return settle(nil, for: key, backTo: window)
        }
        reclosing[made.page.id] = PendingReclose(
            page: made.page, key: key,
            closed: { [weak self] _, handle in self?.settle(handle, for: key, backTo: window) },
            lost: { [weak self] in self?.settle(nil, for: key, backTo: window) })
        subscribe(made.page)
        made.page.requestClose()
    }

    private func settle(_ handle: ClosedPageSessionID?, for key: ContentKey, backTo window: WindowID) {
        recovering.remove(key)
        if let generation = awaitingHandle.removeValue(forKey: key), let pending = creations[key],
            pending.generation == generation
        {
            return make(key, generation: generation, for: pending.maker, restoring: handle)
        }
        guard let handle else { return }
        guard let host = runtimes[window]?.host else { return stage([key.content: handle], in: key.context) }
        host.kept(handle, for: key.content, in: key.context)
    }

    func reclosed(_ page: PageID, with handle: ClosedPageSessionID?) {
        guard let ended = reclosing.removeValue(forKey: page) else { return }
        guard let handle else { return ended.lost() }
        ended.closed(ended.key.content, handle)
    }

    func recloseCancelled(_ page: PageID) {
        guard let ended = reclosing.removeValue(forKey: page) else { return }
        ended.page.release()
        ended.lost()
    }
}
