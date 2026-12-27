import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class TabEditing {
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
    }

    func duplicate(_ content: ContentID) {
        picks.clear()
        guard let store = records.store(holding: content), let tab = records.tab(holding: content),
            let record = tab.contents[id: content]
        else { return }
        if tab.isSplit { return splits.duplicate(tab.id) }
        let holder = pages.holder(of: content).flatMap { window in pages.peers().first { $0.window == window } }
        let page = holder?.contents[content]
        let left = records.keepsAddress(content) && !record.isAt(page?.url) ? page?.url : nil
        let id = UUID()
        var copy = Tab(
            id: TabID(id), contents: [Content(id: ContentID(id), address: record.address, title: record.title)],
            customTitle: tab.customTitle, icon: tab.icon, createdAt: .now, viewedAt: .now)
        if let left {
            copy.contents[id: ContentID(id)]?.address = left
            copy.contents[id: ContentID(id)]?.title = page?.title ?? ""
            copy.customTitle = nil
        }
        let beside = store.records.parent(of: .tab(tab.id)).flatMap { parent in
            store.items(in: parent).firstIndex(of: .tab(tab.id)).map { (parent, $0 + 1) }
        }
        let top = records.ordinaryList(in: selection.shownSpace).map { (ParentID.container($0), 0) }
        guard let place = records.isFavorite(content) || tab.liveLink != nil ? top : beside,
            (try? store.commit(.insertTab(copy, into: place.0, at: place.1))) != nil
        else { return }
        state.created(ContentID(id))
        guard let holder, let clone = page?.duplicate() else {
            pages.ensure(ContentID(id))
            return
        }
        holder.install(clone, for: ContentID(id))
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

    func setAddress(of content: ContentID, to url: URL) {
        _ = try? records.store(holding: content)?.commit(.setSavedAddress(content, url, title: ""))
        pages.live(content)?.load(url)
    }

    func setIcon(_ icon: String?, of content: ContentID) {
        guard let tab = records.tab(holding: content)?.id else { return }
        _ = try? records.store(holding: content)?.commit(.setTabIcon(tab, to: icon))
    }

    func rename(_ content: ContentID, to title: String) {
        guard let tab = records.tab(holding: content)?.id else { return }
        _ = try? records.store(holding: content)?.commit(.renameTab(tab, to: title))
    }

    func togglePin() {
        guard let content = selection.current, let store = records.store(holding: content),
            let tab = store.owner(of: content), let root = store.placement(of: tab),
            store.space(root.space)?.isShared == true
        else { return }
        switch root {
        case .pinned:
            guard let list = records.ordinaryList(in: root.space) else { return }
            let index = store.tab(tab)?.isSplit == true ? 0 : nil
            _ = try? store.commit(.moveItems([.tab(tab)], to: .container(list), at: index))
        case .ordinary: _ = try? store.commit(.moveItems([.tab(tab)], to: .container(.pinned(root.space)), at: nil))
        case .favorites: break
        }
    }

    func toggleFavorite() {
        guard let content = selection.current else { return }
        if records.isFavorite(content) { unfavorite(content) } else { favorite(content, at: nil) }
    }

    func unfavorite(_ content: ContentID) {
        guard records.isFavorite(content), let store = records.store(holding: content),
            let tab = store.owner(of: content), let list = records.ordinaryList(in: selection.shownSpace)
        else { return }
        _ = try? store.commit(.moveItems([.tab(tab)], to: .container(list), at: 0))
    }

    func favorite(_ content: ContentID, at index: Int?) {
        guard let store = records.store(holding: content), let tab = store.owner(of: content),
            let space = records.space(of: content), store.space(space)?.isShared == true
        else { return }
        _ = try? store.commit(.moveItems([.tab(tab)], to: .container(.favorites(space)), at: index))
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
