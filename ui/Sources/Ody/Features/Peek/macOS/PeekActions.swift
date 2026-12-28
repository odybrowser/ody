import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class PeekActions {
    private unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    private var shown: SpaceID { scope.selection.shownSpace }

    var canAddToSplit: Bool {
        scope.peeks.front != nil && !scope.library.showsArchive
            && scope.selection.current.map(scope.splits.canAddPane(beside:)) ?? false
    }

    func addToSplit() {
        guard canAddToSplit, let owner = scope.selection.current, let page = scope.peeks.page(over: owner),
            let host = scope.records.tab(holding: owner), let list = scope.records.ordinaryList(in: shown)
        else { return }
        let tab = scope.opening.make(url: page.url, title: page.title, opener: owner, peekOwner: owner)
        guard let content = tab.contents.ids.first else { return }
        let index = host.contents.index(id: owner).map { $0 + 1 }
        let joined = scope.splits.commit(
            [
                .insertTab(tab, into: .container(list), at: 0),
                .join(tab.id, into: host.id, at: index, orientation: nil),
            ],
            taking: [owner])
        guard joined else { return }
        scope.state.created(content)
        scope.pages.reinstall(page, for: content)
        scope.switching.select(content)
    }

    func expand(_ front: PeekFront, as expansion: PeekExpansion) {
        switch (front.source, expansion) {
        case (.content(let owner), .recreate(let space)):
            guard let page = scope.peeks.page(over: owner) else { return }
            scope.peeks.discard(page)
            if let url = page.url { scope.opening.openRouted(url, in: space) }
        case (.content(let owner), .adopt(let space, let besideSource)):
            guard let page = scope.peeks.page(over: owner) else { return }
            let tab = scope.opening.make(
                url: page.url, title: page.title, opener: besideSource ? owner : nil, peekOwner: owner)
            let content =
                besideSource
                ? scope.opening.insert(tab, after: owner, in: space) : scope.opening.insert(tab, atTopOf: space)
            guard let content else { return }
            scope.pages.reinstall(page, for: content)
            if !besideSource { scope.switching.selectSpace(space) }
            scope.switching.select(content)
        case (.archived(let entry), .reveal(let space)):
            guard let page = scope.pages.peeks[PeekAnchor(entry.rawValue)] else { return }
            scope.features.peek.preview(nil)
            scope.peeks.discard(page)
            scope.switching.selectSpace(space)
        case (.archived(let entry), .restore(let adoptingPage)):
            restore(entry, adoptingPage: adoptingPage)
        default: break
        }
    }

    private func restore(_ entry: ArchiveEntryID, adoptingPage: Bool) {
        guard let page = scope.pages.peeks[PeekAnchor(entry.rawValue)],
            let (store, list) = scope.archive.destination(of: entry, preferring: [shown]),
            let content = store.records.archive[id: entry]?.content.id
        else { return }
        let tab = TabID(content.rawValue)
        let edits: [TabEdit] = [
            .restoreArchived(entry, as: tab, into: list, at: 0),
            .reportPage(content, title: page.title, address: page.url), .markViewed(tab, at: .now),
        ]
        guard (try? store.commit(edits)) != nil else { return }
        scope.features.peek.preview(nil)
        scope.state.created(content)
        if adoptingPage { scope.pages.reinstall(page, for: content) } else { scope.peeks.discard(page) }
        scope.switching.selectSpace(list.space)
        scope.switching.select(content)
    }

    func peekArchived(_ id: UUID) {
        let entry = ArchiveEntryID(id)
        let stores = scope.app.stores
        guard let store = stores.regularStores.first(where: { $0.records.archive[id: entry] != nil }),
            let url = store.records.archive[id: entry]?.content.address
        else { return }
        scope.peeks.closeArchived()
        scope.features.peek.preview(entry)
        let context = store.context
        let window = scope.id
        Task { [weak scope] in
            let made = await scope?.app.runtime.engine.context(context).makePage(
                windowID: window.rawValue, restoring: nil)
            guard let page = made?.page, let scope else { return }
            guard scope.library.showsArchive, scope.features.peek.archived == entry else { return page.drop() }
            guard scope.pages.bind(peek: page, at: PeekAnchor(id), in: context) else { return }
            scope.peeks.animate(page, openedBy: nil)
            page.startObservingThumbnails()
            page.load(url)
        }
    }

    func openSiteSettings() {
        guard let owner = scope.selection.current, let url = scope.front.page?.url,
            let context = scope.records.key(of: owner)?.context,
            var components = URLComponents(string: "chrome://settings/content/siteDetails")
        else { return }
        components.queryItems = [URLQueryItem(name: "site", value: url.absoluteString)]
        guard let settings = components.url else { return }
        let window = scope.id
        Task { [weak scope] in
            let made = await scope?.app.runtime.engine.context(context).makePage(
                windowID: window.rawValue, restoring: nil)
            guard let page = made?.page, let scope else { return }
            guard scope.pages.contents[owner] != nil else { return page.drop() }
            if scope.peeks.present(page, from: owner) { page.load(settings) }
        }
    }
}
