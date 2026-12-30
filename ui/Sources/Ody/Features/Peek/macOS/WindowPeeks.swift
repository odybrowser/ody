import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class WindowPeeks {
    struct Closed {
        let entry: ArchiveEntryID
        let owner: ContentID
        let address: URL?
        let session: PageSessionID?
    }

    var window: () -> NSWindow? = { nil }
    var noted: () -> Void = {}
    var remembered: (ArchiveEntryID) -> Void = { _ in }
    var returned: (PageID) -> Void = { _ in }
    var ended: (UUID) -> Void = { _ in }
    var presented: () -> Void = {}
    var reopenable: [Closed] = []
    var asked: Set<UUID> = []
    let records: WindowRecords
    let selection: WindowSelection
    let pages: WindowPages
    let library: WindowLibrary
    let controller: PeekController
    let transition: PeekTransition
    let requests: PageRequestCenter
    let switching: TabSwitching
    let undo: any UndoRegistering

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, library: WindowLibrary,
        controller: PeekController, transition: PeekTransition, requests: PageRequestCenter,
        switching: TabSwitching, undo: any UndoRegistering
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.library = library
        self.controller = controller
        self.transition = transition
        self.requests = requests
        self.switching = switching
        self.undo = undo
    }

    var archived: PeekAnchor? { controller.archived.map { PeekAnchor($0.rawValue) } }

    var anchor: PeekAnchor? {
        library.showsArchive ? archived : selection.current.map { PeekAnchor($0.rawValue) }
    }

    var front: (any Page)? { anchor.flatMap { pages.peeks[$0] } }

    func page(over content: ContentID) -> (any Page)? { pages.peeks[PeekAnchor(content.rawValue)] }

    @discardableResult
    func present(_ page: any Page, from opener: ContentID) -> Bool {
        let anchor = PeekAnchor(opener.rawValue)
        if let current = pages.peeks[anchor] {
            archive(current, of: opener)
            pages.runtime.unbind(PageID(current.id))
            current.close()
        }
        guard let context = records.key(of: opener)?.context, pages.bind(peek: page, at: anchor, in: context) else {
            page.drop()
            return false
        }
        animate(page, openedBy: pages.contents[opener])
        page.startObservingThumbnails()
        presented()
        return true
    }

    func animate(_ page: any Page, openedBy opener: (any Page)?) {
        guard front?.id == page.id else { return }
        transition.present(page.id) { [weak self] in await PeekSource.opening(from: opener, in: self?.window()) }
    }

    func close() {
        guard let page = front, let anchor else { return }
        let inArchive = anchor == archived
        let opener = inArchive ? nil : pages.contents[ContentID(anchor.rawValue)]
        transition.dismiss(page.id, to: PeekSource.dismissing(to: opener, in: window())) { [weak self] in
            if self?.pages.peeks[anchor]?.id == page.id { self?.close(page, inArchive: inArchive) }
        }
    }

    func closeAtOnce() {
        guard let page = front else { return }
        close(page, inArchive: anchor == archived)
    }

    func closeArchived() {
        guard let anchor = archived, let page = pages.peeks[anchor] else { return }
        controller.preview(nil)
        pages.runtime.requestClose(PageID(page.id))
    }

    func discard(_ page: any Page) {
        requests.pageEnded(PageID(page.id))
        pages.discard(page)
    }

    func drop(over contents: [ContentID]) {
        for content in contents {
            if let page = page(over: content) { discard(page) }
        }
    }

    func archive(_ page: any Page, of owner: ContentID) {
        guard !records.kind.isPrivate, let store = records.store(holding: owner),
            let space = records.root(of: owner)?.space
        else { return }
        let content = Content(id: ContentID(page.id), address: page.url, title: page.title)
        let record = ArchiveRecord(
            content: content, origin: store.records.archiveOrigin(of: space), archivedAt: .now, reason: .manual)
        _ = try? store.commit(.putArchive(record))
    }

    func archiveAll() {
        for (anchor, page) in pages.peeks where anchor != archived {
            let owner = ContentID(anchor.rawValue)
            if records.content(owner) != nil { archive(page, of: owner) }
        }
    }

    func reconcile() {
        for (anchor, page) in pages.peeks where anchor != archived {
            guard records.content(ContentID(anchor.rawValue)) == nil else { continue }
            pages.runtime.unbind(PageID(page.id))
            page.close()
        }
    }

    private func close(_ page: any Page, inArchive: Bool) {
        controller.closing(PageID(page.id))
        guard pages.runtime.requestClose(PageID(page.id)) else { return }
        if !inArchive { asked.insert(page.id) }
    }
}
