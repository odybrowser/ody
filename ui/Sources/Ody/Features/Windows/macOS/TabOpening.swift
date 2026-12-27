import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class TabOpening {
    var announce: (ContentID, (any Page)?) -> Void = { _, _ in }
    var leaveLibrary: () -> Void = {}
    var focus: (PageID) -> Void = { _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let state: WindowState
    private let pages: WindowPages
    private let switching: TabSwitching
    private let waiting: WindowWaitingNavigations

    init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: WindowPages,
        switching: TabSwitching, waiting: WindowWaitingNavigations
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.waiting = waiting
    }

    func make(url: URL?, title: String = "", opener: ContentID? = nil, peekOwner: ContentID? = nil) -> Tab {
        let id = UUID()
        let before = selection.noteCreation(ContentID(id), opener: opener, peekOwner: peekOwner)
        let content = Content(
            id: ContentID(id), address: url, title: title, opener: opener, shownBeforeCreation: before)
        return Tab(id: TabID(id), contents: [content], createdAt: .now, viewedAt: .now)
    }

    @discardableResult
    func insert(_ tab: Tab, atTopOf space: SpaceID) -> ContentID? {
        guard let list = records.ordinaryList(in: space) else { return nil }
        return insert(tab, into: .container(list), at: 0)
    }

    @discardableResult
    func insert(_ tab: Tab, into parent: ParentID, at index: Int?) -> ContentID? {
        guard let space = records.store(holding: parent)?.records.root(of: parent)?.space,
            let store = records.store(owning: space), let content = tab.contents.ids.first,
            (try? store.commit(.insertTab(tab, into: parent, at: index))) != nil
        else { return nil }
        state.created(content)
        return content
    }

    @discardableResult
    func insert(_ tab: Tab, after opener: ContentID, in shown: SpaceID) -> ContentID? {
        guard let space = records.space(of: opener) ?? Optional(shown), let list = records.ordinaryList(in: space),
            let store = records.store(owning: space)
        else { return nil }
        let siblings = store.items(in: .container(list))
        let anchor = records.item(of: opener)
        var group: Set<ContentID> = [opener]
        if let tab = records.tab(holding: opener) { group.formUnion(tab.contents.ids) }
        var index = anchor.flatMap(siblings.firstIndex(of:)).map { $0 + 1 } ?? 0
        while index < siblings.count, let next = siblings[index].tab.flatMap(store.tab),
            let parent = next.contents.first?.opener, group.contains(parent)
        {
            group.formUnion(next.contents.ids)
            index += 1
        }
        return insert(tab, into: .container(list), at: index)
    }

    func newTab(_ url: URL, opener: ContentID? = nil) {
        guard let content = insert(make(url: url, opener: opener), atTopOf: selection.shownSpace) else { return }
        switching.select(content)
    }

    func openRouted(_ url: URL, in space: SpaceID, background: Bool = false, from opener: (any Page)? = nil) {
        guard !background else {
            guard let content = insert(make(url: url), atTopOf: space) else { return }
            pages.ensure(content)
            return announce(content, opener)
        }
        leaveLibrary()
        if space != selection.shownSpace { switching.selectSpace(space) }
        newTab(url)
    }

    func openInBackground(_ url: URL, from opener: (any Page)?) {
        guard let content = insert(make(url: url), atTopOf: selection.shownSpace) else { return }
        pages.ensure(content)
        announce(content, opener)
    }

    func place(_ page: any Page, isActive: Bool, in context: ContextID) {
        let shown = selection.shownSpace
        let space =
            records.context(of: shown) == context
            ? shown : records.spaces.first { records.context(of: $0) == context }
        guard let space, let content = insert(make(url: page.url), atTopOf: space) else { return page.drop() }
        pages.install(page, for: content)
        if isActive { switching.reveal(content) }
    }

    func openSaved(_ url: URL, in content: ContentID) {
        switching.select(content)
        load(url, in: content)
    }

    func load(_ url: URL, in content: ContentID) {
        waiting.cancel(content)
        let ensured = pages.ensure(content)
        if let page = pages.contents[content] {
            page.load(url)
            return focus(PageID(page.id))
        }
        switch ensured {
        case .creating, .joined: waiting.hold(url, for: content, until: .creation)
        case .deferred: waiting.hold(url, for: content, until: .handoff)
        default: break
        }
    }
}
