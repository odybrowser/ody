import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

extension StoreLiveFolders {
    func repositories(in folder: FolderID) -> [String] {
        var seen = Set<String>()
        return cached(in: folder).map { GitHubPullRequest.repository(of: $0.url) }
            .filter { seen.insert($0.lowercased()).inserted }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func toggle(_ filter: GitHubPullRequestFilter, in folder: FolderID) {
        guard let live = self.folder(folder) else { return }
        var enabled = live.enabledFilters
        enabled.formSymmetricDifference([filter])
        choose(in: folder) { $0.filters = Set(enabled.map(\.rawValue)) }
        refresh(folder, manual: true)
    }

    func setFetchInterval(_ interval: LiveFolderFetchInterval, in folder: FolderID) {
        choose(in: folder) { $0.fetchMinutes = interval.rawValue }
    }

    func toggleDrafts(in folder: FolderID) {
        guard let live = self.folder(folder) else { return }
        choose(in: folder) { $0.includesDrafts = !live.includesDrafts }
        if let known = live.fetchedRequests { reconcile(known, in: folder, at: .now) }
        refresh(folder, manual: true)
    }

    func toggleRepository(_ name: String, in folder: FolderID) {
        guard var live = self.folder(folder), let store = store(holding: folder) else { return }
        let requests = cached(in: folder)
        live.toggleRepository(name)
        choose(in: folder) { $0.hiddenRepositories = live.hiddenRepositories }
        var status = fetched[folder] ?? Fetched(context: store.context)
        status.requests = requests
        setFetched(status, for: folder)
        reconcile(requests, in: folder, repository: name, at: .now)
    }

    func unhide(_ link: URL, in folder: FolderID) -> Bool {
        guard let live = self.folder(folder), live.hidden.contains(link) else { return true }
        choose(in: folder) { $0.hiddenLinks.remove(link) }
        return live.includesRepository(GitHubPullRequest.repository(of: link))
    }

    func reconcile(_ requests: [GitHubPullRequest], in folder: FolderID, repository: String? = nil, at now: Date) {
        guard let live = self.folder(folder), let store = store(holding: folder) else { return }
        let rows = rows(in: folder)
        let current = Set(kept().compactMap { store.owner(of: $0)?.rawValue })
        let plan = LiveFolderRows.plan(
            requests, rows: rows.map { LiveFolderRow(id: $0.tab.id.rawValue, url: $0.url) }, folder: live,
            repository: repository, keeping: current, at: now)
        var edits: [TabEdit] = []
        if !plan.removed.isEmpty { edits.append(.removeItems(plan.removed.map { .tab(TabID($0)) })) }
        for (id, title) in plan.retitled where !plan.removed.contains(id) {
            guard let row = rows.first(where: { $0.tab.id.rawValue == id }), let content = row.tab.contents.first,
                content.title != title
            else { continue }
            edits.append(.setSavedAddress(content.id, content.address ?? row.url, title: title))
        }
        for (index, request) in plan.inserted.enumerated() {
            let id = UUID()
            let content = Content(id: ContentID(id), address: request.url, title: request.title)
            edits.append(
                .insertTab(
                    Tab(id: TabID(id), contents: [content], liveLink: request.url), into: .folder(folder), at: index))
        }
        if !edits.isEmpty { _ = try? store.commit(edits) }
    }

    private func choose(in folder: FolderID, _ change: (inout ManagedFolderChoices) -> Void) {
        guard let store = store(holding: folder), let record = store.folder(folder) else { return }
        var choices = record.choices ?? ManagedFolderChoices()
        change(&choices)
        _ = try? store.commit(.setFolderChoices(folder, to: choices))
    }
}
