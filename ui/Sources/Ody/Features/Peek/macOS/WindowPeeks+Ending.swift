import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

extension WindowPeeks {
    func closeCancelled(_ page: UUID) {
        transition.restore(page)
        asked.remove(page)
    }

    func pageEnded(at anchor: PeekAnchor, session: PageSessionID?) {
        guard let page = pages.peeks[anchor] else { return }
        let owner = ContentID(anchor.rawValue)
        pages.runtime.unbind(PageID(page.id))
        requests.pageEnded(PageID(page.id))
        if asked.remove(page.id) != nil, records.content(owner) != nil {
            archive(page, of: owner)
            remember(
                Closed(entry: ArchiveEntryID(page.id), owner: owner, address: page.url, session: session))
        }
        if anchor == archived { controller.preview(nil) }
        if let shown = pages.shown { returned(PageID(shown.id)) }
        ended(page.id)
    }

    @discardableResult
    func reopen(_ entry: ArchiveEntryID) -> Bool {
        guard let index = reopenable.firstIndex(where: { $0.entry == entry }) else { return false }
        let closed = reopenable.remove(at: index)
        undo.remove(id: closed.entry.rawValue)
        reopen(closed)
        return true
    }

    private func remember(_ closed: Closed) {
        reopenable.append(closed)
        if reopenable.count > ClosedTabs.limit { reopenable.removeFirst() }
        remembered(closed.entry)
        noted()
        undo.register(UndoStrings.closePeek, id: closed.entry.rawValue) { [weak self] in
            guard let self, let index = reopenable.firstIndex(where: { $0.entry == closed.entry }) else { return }
            reopenable.remove(at: index)
            reopen(closed)
            undo.register(UndoStrings.closePeek, id: UUID()) { [weak self] in
                guard let self, let page = page(over: closed.owner) else { return }
                if pages.runtime.requestClose(PageID(page.id)) { asked.insert(page.id) }
            }
        }
    }

    private func reopen(_ closed: Closed) {
        let owner = closed.owner
        guard let key = records.key(of: owner), let space = records.space(of: owner),
            PeekReopening(sourceExists: true, hasPeek: page(over: owner) != nil) == .reopen
        else { return }
        switching.selectSpace(space)
        switching.leaveLibrary()
        switching.select(owner)
        pages.ensureBrowser(in: key.context)
        let engine = pages.runtime.engine
        let window = records.window
        Task { [weak self] in
            let made = await engine.context(key.context).makePage(windowID: window.rawValue, restoring: closed.session)
            guard let made, let self else { return }
            guard records.content(owner) != nil, page(over: owner) == nil else { return made.page.drop() }
            guard present(made.page, from: owner) else { return }
            _ = try? records.store(holding: owner)?.commit(.deleteArchived(closed.entry))
            if !made.restored, let url = closed.address { made.page.load(url) }
        }
    }
}
