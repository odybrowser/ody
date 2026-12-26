import Foundation
import OdyApplication

extension SidebarState {
    func gitHubFolders(in spaceID: UUID) -> [SidebarFolder] {
        guard let root = space(spaceID)?.pinnedRootID else { return [] }
        return tree.descendants(of: root).compactMap { $0.folder }.filter { $0.gitHub != nil }
    }

    mutating func resetMovedLiveFolders() {
        for item in tree.items.values {
            guard var folder = item.folder, let live = folder.gitHub,
                let profileID = space(containingItem: item.id)?.profileID, profileID != live.profileID
            else { continue }
            for child in item.childIDs where tree.tab(child)?.liveURL != nil { tree.remove(child) }
            folder.gitHub = GitHubLiveFolder(profileID: profileID)
            folder.gitHub?.enabledFilters = live.enabledFilters
            tree.update(folder.id) { $0.kind = .folder(folder) }
        }
    }

    mutating func updateLiveFolder(_ id: UUID, _ change: (inout GitHubLiveFolder) -> Void) {
        tree.update(id) { item in
            guard var folder = item.folder, var live = folder.gitHub else { return }
            change(&live)
            folder.gitHub = live
            item.kind = .folder(folder)
        }
    }

    private func cachedPullRequests(in folderID: UUID) -> [GitHubPullRequest] {
        if let cached = tree.folder(folderID)?.gitHub?.fetchedRequests { return cached }
        return tree.tabs(under: folderID).compactMap { tab in
            tab.liveURL.map { GitHubPullRequest(url: $0, title: tab.title) }
        }
    }

    func pullRequest(for tabID: UUID) -> GitHubPullRequest? {
        guard let url = tree.tab(tabID)?.liveURL, let parentID = tree[tabID]?.parentID else { return nil }
        return tree.folder(parentID)?.gitHub?.fetchedRequests?.first { $0.url == url }
    }

    func liveFolderRepositories(in folderID: UUID) -> [String] {
        var seen = Set<String>()
        return cachedPullRequests(in: folderID).map { GitHubPullRequest.repository(of: $0.url) }
            .filter { seen.insert($0.lowercased()).inserted }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    mutating func toggleLiveFolderRepository(_ name: String, in folderID: UUID, keeping current: Set<UUID>) {
        let requests = cachedPullRequests(in: folderID)
        updateLiveFolder(folderID) {
            $0.fetchedRequests = requests
            $0.toggleRepository(name)
        }
        reconcilePullRequests(requests, in: folderID, repository: name, keeping: current, at: .now)
    }

    mutating func applyPullRequests(_ requests: [GitHubPullRequest], to folderID: UUID, keeping current: Set<UUID>) {
        let now = Date.now
        let cached = cachedPullRequests(in: folderID)
        let requests = LiveFolderRows.dated(requests, after: cached, at: now)
        reconcilePullRequests(requests, in: folderID, keeping: current, at: now)
        let kept = Set(tree.tabs(under: folderID).compactMap(\.liveURL))
        let remembered = LiveFolderRows.remembered(requests, cached: cached, kept: kept)
        updateLiveFolder(folderID) { $0.fetchedRequests = remembered }
    }

    private mutating func reconcilePullRequests(
        _ requests: [GitHubPullRequest], in folderID: UUID, repository: String? = nil, keeping current: Set<UUID>,
        at now: Date
    ) {
        guard let live = tree.folder(folderID)?.gitHub else { return }
        let rows = (tree[folderID]?.childIDs ?? []).compactMap { id in
            tree.tab(id)?.liveURL.map { LiveFolderRow(id: id, url: $0) }
        }
        let plan = LiveFolderRows.plan(
            requests, rows: rows, folder: live, repository: repository, keeping: current, at: now)
        for id in plan.removed { tree.remove(id) }
        for (id, title) in plan.retitled {
            tree.update(id) { item in
                guard var tab = item.tab else { return }
                tab.title = title
                item.kind = .tab(tab)
            }
        }
        for (index, request) in plan.inserted.enumerated() {
            let tab = SidebarTab(id: UUID(), title: request.title, url: request.url, liveURL: request.url)
            tree.insert(SidebarItem(id: tab.id, kind: .tab(tab)), into: folderID, at: index)
        }
    }
}
