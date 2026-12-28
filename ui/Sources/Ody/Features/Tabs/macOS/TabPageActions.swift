import Foundation
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class TabPageActions {
    var toast: (ToastMessage, Toast.Location) -> Void = { _, _ in }
    var closePeek: (ContentID) -> Void = { _ in }
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let pages: WindowPages
    let switching: TabSwitching
    let picks: SidebarPicks
    let favicons: SavedFavicons
    let splits: SplitEditing
    private let copies: TabDuplication

    init(
        records: WindowRecords, selection: WindowSelection, state: WindowState, pages: WindowPages,
        switching: TabSwitching, picks: SidebarPicks, favicons: SavedFavicons, splits: SplitEditing
    ) {
        self.records = records
        self.selection = selection
        self.state = state
        self.pages = pages
        self.switching = switching
        self.picks = picks
        self.favicons = favicons
        self.splits = splits
        copies = TabDuplication(records: records, selection: selection, state: state)
    }

    func duplicate(_ content: ContentID) {
        picks.clear()
        guard let tab = records.tab(holding: content) else { return }
        if tab.isSplit { return splits.duplicate(tab.id) }
        let holder = pages.holder(of: content).flatMap { window in pages.peers().first { $0.window == window } }
        let page = holder?.contents[content]
        guard let copy = copies.copy(content, at: page?.url, titled: page?.title) else { return }
        guard let holder, let clone = page?.duplicate() else {
            pages.ensure(copy)
            return
        }
        holder.install(clone, for: copy)
    }

    func duplicateSelection() {
        let picked = picks.tabs
        let tabs =
            picked.isEmpty ? selection.current.flatMap { records.tab(holding: $0)?.id }.map { [$0] } ?? [] : picked
        for tab in tabs {
            guard let record = records.tab(tab), let first = record.contents.ids.first else { continue }
            if record.isSplit { splits.duplicate(tab) } else { duplicate(first) }
        }
    }

    func keepCurrentAddress(of content: ContentID) {
        guard let page = pages.live(content), let url = page.url else { return }
        _ = try? records.store(holding: content)?.commit(.setSavedAddress(content, url, title: page.title))
        if let favicon = page.favicon { favicons.set(favicon, for: content) }
    }

    func separatePage(of content: ContentID) {
        guard records.content(content)?.address != nil else { return }
        closePeek(content)
        if let page = pages.contents[content] {
            pages.forgot(content)
            pages.placeholders[content] = nil
            let id = UUID()
            let tab = Tab(
                id: TabID(id), contents: [Content(id: ContentID(id), address: page.url, title: page.title)],
                createdAt: .now)
            if let list = records.ordinaryList(in: selection.shownSpace),
                (try? records.store(owning: selection.shownSpace)?.commit(
                    .insertTab(tab, into: .container(list), at: 0)))
                    != nil
            {
                state.created(ContentID(id))
                pages.reinstall(page, for: ContentID(id))
                toast(.backgroundTabCreated(id, space: nil), .contentCard)
            }
        }
        if selection.presented.contains(content) { pages.ensurePresented() } else { switching.select(content) }
    }
}
