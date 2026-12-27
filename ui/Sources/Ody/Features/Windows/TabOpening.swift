import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabOpening {
    package var announce: (ContentID, PageID?) -> Void = { _, _ in }
    package var leaveLibrary: () -> Void = {}
    package var focus: (PageID) -> Void = { _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let state: WindowState
    private let pages: any TabPages
    private let switching: TabSwitching
    private let waiting: WindowWaitingNavigations

    package init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: any TabPages,
        switching: TabSwitching, waiting: WindowWaitingNavigations
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.waiting = waiting
    }

    package func make(url: URL?, title: String = "", opener: ContentID? = nil, peekOwner: ContentID? = nil) -> Tab {
        let id = UUID()
        let before = selection.noteCreation(ContentID(id), opener: opener, peekOwner: peekOwner)
        let content = Content(
            id: ContentID(id), address: url, title: title, opener: opener, shownBeforeCreation: before)
        return Tab(id: TabID(id), contents: [content], createdAt: .now, viewedAt: .now)
    }

    @discardableResult
    package func insert(_ tab: Tab, atTopOf space: SpaceID) -> ContentID? {
        guard let list = records.ordinaryList(in: space) else { return nil }
        return insert(tab, into: .container(list), at: 0)
    }

    @discardableResult
    package func insert(_ tab: Tab, into parent: ParentID, at index: Int?) -> ContentID? {
        guard let space = records.store(holding: parent)?.records.root(of: parent)?.space,
            let store = records.store(owning: space), let content = tab.contents.ids.first,
            (try? store.commit(.insertTab(tab, into: parent, at: index))) != nil
        else { return nil }
        state.created(content)
        return content
    }

    @discardableResult
    package func insert(_ tab: Tab, after opener: ContentID, in shown: SpaceID) -> ContentID? {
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

    package func newTab(_ url: URL, opener: ContentID? = nil) {
        guard let content = insert(make(url: url, opener: opener), atTopOf: selection.shownSpace) else { return }
        switching.select(content)
    }

    package func openRouted(_ url: URL, in space: SpaceID, background: Bool = false, from opener: PageID? = nil) {
        guard !background else {
            guard let content = insert(make(url: url), atTopOf: space) else { return }
            pages.ensure(content, restoring: nil)
            return announce(content, opener)
        }
        leaveLibrary()
        if space != selection.shownSpace { switching.selectSpace(space) }
        newTab(url)
    }

    package func openInBackground(_ url: URL, from opener: PageID?) {
        guard let content = insert(make(url: url), atTopOf: selection.shownSpace) else { return }
        pages.ensure(content, restoring: nil)
        announce(content, opener)
    }

    package func openSaved(_ url: URL, in content: ContentID) {
        switching.select(content)
        load(url, in: content)
    }

    package func load(_ url: URL, in content: ContentID) {
        waiting.cancel(content)
        let ensured = pages.ensure(content, restoring: nil)
        if let page = pages.load(url, in: content) { return focus(page) }
        switch ensured {
        case .creating, .joined: waiting.hold(url, for: content, until: .creation)
        case .deferred: waiting.hold(url, for: content, until: .handoff)
        default: break
        }
    }
}
