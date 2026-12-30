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
        var error: GitHubFolderError?
        var requests: [GitHubPullRequest]?
    }

    private(set) var fetched: [FolderID: Fetched] = [:]
    @ObservationIgnored var quitting: () -> Bool = { false }
    @ObservationIgnored var kept: () -> Set<ContentID> = { [] }
    @ObservationIgnored var shownSpaces: () -> Set<SpaceID> = { [] }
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

    func folder(_ id: FolderID) -> GitHubLiveFolder? {
        guard let store = store(holding: id), let record = store.folder(id) else { return nil }
        var live = GitHubLiveFolder(profileID: store.context.profile.rawValue)
        live.hidden = record.choices?.hiddenLinks ?? []
        live.filters = record.choices?.filters.map { Set($0.compactMap(GitHubPullRequestFilter.init(rawValue:))) }
        live.hiddenRepositories = record.choices?.hiddenRepositories
        live.interval = record.choices?.fetchMinutes.flatMap(LiveFolderFetchInterval.init(rawValue:))
        live.drafts = record.choices?.includesDrafts
        guard let status = fetched[id], status.context == store.context else { return live }
        live.lastFetch = status.lastFetch
        live.failedSince = status.failedSince
        live.error = status.error
        live.fetchedRequests = status.requests
        return live
    }

    func liveFolder(_ id: UUID) -> GitHubLiveFolder? { folder(FolderID(id)) }

    func isShown(_ id: UUID) -> Bool {
        let folder = FolderID(id)
        guard let space = store(holding: folder)?.records.root(of: ItemID.folder(folder))?.space else {
            return false
        }
        return shownSpaces().contains(space)
    }

    func shownRequests(_ id: UUID) -> [GitHubPullRequest] {
        let folder = FolderID(id)
        let known = Dictionary(cached(in: folder).map { ($0.url, $0) }) { first, _ in first }
        return rows(in: folder).map {
            known[$0.url] ?? GitHubPullRequest(url: $0.url, title: $0.tab.contents.first?.title ?? "")
        }
    }

    func apply(_ result: Result<[GitHubPullRequest], GitHubFolderError>, to id: UUID, at now: Date) {
        let folder = FolderID(id)
        guard let store = store(holding: folder) else { return }
        var status =
            fetched[folder].flatMap { $0.context == store.context ? $0 : nil } ?? Fetched(context: store.context)
        status.lastFetch = now
        switch result {
        case .success(let requests):
            let cached = cached(in: folder)
            let dated = LiveFolderRows.dated(requests, after: cached, at: now)
            reconcile(dated, in: folder, at: now)
            let links = Set(rows(in: folder).map(\.url))
            status.requests = LiveFolderRows.remembered(dated, cached: cached, kept: links)
            status.error = nil
            status.failedSince = nil
        case .failure(let error):
            status.error = error
            status.failedSince = status.failedSince ?? now
        }
        fetched[folder] = status
    }

    func setFetched(_ status: Fetched, for folder: FolderID) {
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

    func request(for content: ContentID) -> GitHubPullRequest? {
        for store in stores.regularStores {
            guard let tab = store.records.owner(of: content), let link = tab.liveLink,
                let folder = store.records.parent(of: .tab(tab.id))?.folder
            else { continue }
            return fetched[folder]?.requests?.first { $0.url == link }
        }
        return nil
    }

    func rows(in folder: FolderID) -> [(tab: Tab, url: URL)] {
        guard let store = store(holding: folder) else { return [] }
        return store.items(in: .folder(folder)).compactMap { item in
            item.tab.flatMap(store.tab).flatMap { tab in tab.liveLink.map { (tab, $0) } }
        }
    }

    func cached(in folder: FolderID) -> [GitHubPullRequest] {
        if let known = self.folder(folder)?.fetchedRequests { return known }
        return rows(in: folder).map { GitHubPullRequest(url: $0.url, title: $0.tab.contents.first?.title ?? "") }
    }
}
