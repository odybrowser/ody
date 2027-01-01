import Foundation
import Observation
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

@MainActor
@Observable
final class StoreLiveFolders: LiveFolderHost {
    struct Fetched {
        var context: ContextID
        var lastFetch: Date?
        var failedSince: Date?
        var error: LiveFolderError?
        var listing: LiveFolderListing?
    }

    private(set) var fetched: [FolderID: Fetched] = [:]
    @ObservationIgnored var quitting: () -> Bool = { false }
    @ObservationIgnored var kept: () -> Set<ContentID> = { [] }
    @ObservationIgnored var shownSpaces: () -> Set<SpaceID> = { [] }
    @ObservationIgnored var lookUpIcon: (ContentID, [URL], ProfileID) -> Void = { _, _, _ in }
    @ObservationIgnored let stores: ContextStores
    @ObservationIgnored let refreshes: LiveFolderRefreshes

    init(stores: ContextStores, refreshes: LiveFolderRefreshes) {
        self.stores = stores
        self.refreshes = refreshes
        refreshes.host = self
    }

    var isQuitting: Bool { quitting() }

    func store(holding folder: FolderID) -> TabStore? {
        stores.regularStores.first { $0.folder(folder)?.isManaged == true }
    }

    func folder(_ id: FolderID) -> LiveFolder? {
        guard let store = store(holding: id), let record = store.folder(id), let source = record.management?.source
        else { return nil }
        var live = LiveFolder(profileID: store.context.profile.rawValue, source: source)
        live.hidden = record.choices?.hiddenLinks ?? []
        live.filters = record.choices?.filters
        live.hiddenRepositories = record.choices?.hiddenRepositories
        live.interval = record.choices?.fetchMinutes.flatMap(LiveFolderFetchInterval.init(rawValue:))
        live.drafts = record.choices?.includesDrafts
        live.address = record.choices?.feedAddress
        live.limit = record.choices?.itemLimit.flatMap(FeedItemLimit.init(rawValue:))
        live.age = record.choices?.maxAgeHours.flatMap(FeedAge.init(rawValue:))
        guard let status = fetched[id], status.context == store.context else { return live }
        live.lastFetch = status.lastFetch
        live.failedSince = status.failedSince
        live.error = status.error
        live.listing = status.listing
        return live
    }

    func liveFolder(_ id: UUID) -> LiveFolder? { folder(FolderID(id)) }

    func isShown(_ id: UUID) -> Bool {
        let folder = FolderID(id)
        guard let space = store(holding: folder)?.records.root(of: ItemID.folder(folder))?.space else {
            return false
        }
        return shownSpaces().contains(space)
    }

    func shown(_ id: UUID) -> LiveFolderListing {
        let folder = FolderID(id)
        let rows = rows(in: folder)
        switch cached(in: folder) {
        case .pullRequests(let requests):
            let known = Dictionary(requests.map { ($0.url, $0) }) { first, _ in first }
            return .pullRequests(
                rows.map { known[$0.url] ?? GitHubPullRequest(url: $0.url, title: $0.tab.contents.first?.title ?? "") })
        case .items(let items):
            let known = Dictionary(items.map { ($0.url, $0) }) { first, _ in first }
            let grouped = self.folder(folder)?.source.listsRepositories == true
            return .items(rows.map { known[$0.url] ?? bare($0, grouped: grouped) })
        }
    }

    private func bare(_ row: (tab: Tab, url: URL), grouped: Bool) -> LiveFolderItem {
        LiveFolderItem(
            url: row.url, title: row.tab.contents.first?.title ?? "",
            group: grouped ? GitHubPullRequest.repository(of: row.url) : nil)
    }

    func apply(_ result: Result<LiveFolderRead, LiveFolderError>, to id: UUID, at now: Date) {
        let folder = FolderID(id)
        guard let store = store(holding: folder) else { return }
        var status =
            fetched[folder].flatMap { $0.context == store.context ? $0 : nil } ?? Fetched(context: store.context)
        status.lastFetch = now
        switch result {
        case .success(let read):
            var listing = read.listing
            let cached = cached(in: folder).pullRequests
            if case .pullRequests(let requests) = listing {
                listing = .pullRequests(LiveFolderRows.dated(requests, after: cached, at: now))
            }
            let inserted = reconcile(listing, in: folder, at: now)
            if case .pullRequests(let dated) = listing {
                let links = Set(rows(in: folder).map(\.url))
                listing = .pullRequests(LiveFolderRows.remembered(dated, cached: cached, kept: links))
            }
            status.listing = listing
            status.error = nil
            status.failedSince = nil
            if let title = read.title { adopt(title, in: folder) }
            if let offered = read.offered { forgetHidden(outside: offered, in: folder) }
            for (content, page) in inserted where self.folder(folder)?.source == .feed {
                lookUpIcon(content, [page] + (read.site.map { [$0] } ?? []), store.context.profile)
            }
        case .failure(let error):
            status.error = error
            status.failedSince = status.failedSince ?? now
        }
        fetched[folder] = status
    }

    func setFetched(_ status: Fetched?, for folder: FolderID) {
        fetched[folder] = status
    }

    func refresh(_ folder: FolderID, manual: Bool) {
        refreshes.refresh(folder.rawValue, manual: manual)
    }

    func refresh(in space: SpaceID) {
        guard let store = stores.store(owning: space), store.space(space)?.isShared == true else { return }
        for folder in store.records.descendants(of: .container(.pinned(space))).compactMap(\.folder)
        where store.folder(folder)?.isManaged == true {
            refresh(folder, manual: false)
        }
    }

    func prune() {
        fetched = fetched.filter { store(holding: $0.key)?.context == $0.value.context }
        refreshes.follow(
            Set(stores.regularStores.flatMap { $0.records.folders.values.filter(\.isManaged).map(\.id.rawValue) }))
    }

    private func row(of content: ContentID) -> (store: TabStore, folder: FolderID, link: URL)? {
        for store in stores.regularStores {
            guard let tab = store.records.owner(of: content), let link = tab.liveLink,
                let folder = store.records.parent(of: .tab(tab.id))?.folder
            else { continue }
            return (store, folder, link)
        }
        return nil
    }

    func subtitle(for content: ContentID) -> String? {
        row(of: content).flatMap { fetched[$0.folder]?.listing?.subtitle(of: $0.link) }
    }

    func numberTitle(for content: ContentID) -> String? {
        row(of: content).flatMap { $0.store.folder($0.folder)?.management?.source.numberTitle }
    }

    func rows(in folder: FolderID) -> [(tab: Tab, url: URL)] {
        guard let store = store(holding: folder) else { return [] }
        return store.items(in: .folder(folder)).compactMap { item in
            item.tab.flatMap(store.tab).flatMap { tab in tab.liveLink.map { (tab, $0) } }
        }
    }

    func cached(in folder: FolderID) -> LiveFolderListing {
        let live = self.folder(folder)
        if let known = live?.listing { return known }
        let rows = rows(in: folder)
        if live?.source == .gitHubPullRequests {
            return .pullRequests(
                rows.map { GitHubPullRequest(url: $0.url, title: $0.tab.contents.first?.title ?? "") })
        }
        return .items(rows.map { bare($0, grouped: live?.source.listsRepositories == true) })
    }
}

extension FolderManagement {
    var source: LiveFolderSource {
        switch self {
        case .gitHubPullRequests: .gitHubPullRequests
        case .gitHubIssues: .gitHubIssues
        case .feed: .feed
        }
    }
}
