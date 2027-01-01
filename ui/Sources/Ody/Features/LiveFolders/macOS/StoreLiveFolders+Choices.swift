import Foundation
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

extension StoreLiveFolders {
    func repositories(in folder: FolderID) -> [String] {
        var seen = Set<String>()
        return cached(in: folder).links.map(GitHubPullRequest.repository(of:))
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

    func toggle(_ filter: GitHubIssueFilter, in folder: FolderID) {
        guard let live = self.folder(folder) else { return }
        var enabled = live.issueFilters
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
        if let known = live.listing { reconcile(known, in: folder, at: .now) }
        refresh(folder, manual: true)
    }

    func toggleRepository(_ name: String, in folder: FolderID) {
        guard var live = self.folder(folder), let store = store(holding: folder) else { return }
        let listing = cached(in: folder)
        live.toggleRepository(name)
        choose(in: folder) { $0.hiddenRepositories = live.hiddenRepositories }
        var status = fetched[folder] ?? Fetched(context: store.context)
        status.listing = listing
        setFetched(status, for: folder)
        reconcile(listing, in: folder, repository: name, at: .now)
    }

    func setFeedAddress(_ address: URL, in folder: FolderID) {
        guard let store = store(holding: folder), let record = store.folder(folder),
            let old = record.choices?.feedAddress, old != address
        else { return }
        let named = record.title == (record.choices?.feedTitle ?? FeedAddress.title(of: old))
        choose(in: folder) {
            $0.feedAddress = address
            $0.feedTitle = nil
            $0.hiddenLinks = []
        }
        if named { _ = try? store.commit(.renameFolder(folder, to: FeedAddress.title(of: address))) }
        setFetched(nil, for: folder)
        refresh(folder, manual: true)
    }

    func setItemLimit(_ limit: FeedItemLimit, in folder: FolderID) {
        choose(in: folder) { $0.itemLimit = limit.rawValue }
        refresh(folder, manual: true)
    }

    func setMaxAge(_ age: FeedAge, in folder: FolderID) {
        choose(in: folder) { $0.maxAgeHours = age.rawValue }
        refresh(folder, manual: true)
    }

    func adopt(_ title: String, in folder: FolderID) {
        guard let store = store(holding: folder), let record = store.folder(folder),
            let address = record.choices?.feedAddress, title != record.title,
            record.title == (record.choices?.feedTitle ?? FeedAddress.title(of: address))
        else { return }
        guard (try? store.commit(.renameFolder(folder, to: title))) != nil else { return }
        choose(in: folder) { $0.feedTitle = store.folder(folder)?.title }
    }

    func forgetHidden(outside offered: Set<URL>, in folder: FolderID) {
        guard let hidden = store(holding: folder)?.folder(folder)?.choices?.hiddenLinks,
            !hidden.isSubset(of: offered)
        else { return }
        choose(in: folder) { $0.hiddenLinks.formIntersection(offered) }
    }

    func unhide(_ link: URL, in folder: FolderID) -> Bool {
        guard let live = self.folder(folder), live.hidden.contains(link) else { return true }
        choose(in: folder) { $0.hiddenLinks.remove(link) }
        return !live.source.listsRepositories || live.includesRepository(GitHubPullRequest.repository(of: link))
    }

    @discardableResult
    func reconcile(
        _ listing: LiveFolderListing, in folder: FolderID, repository: String? = nil, at now: Date
    ) -> [(ContentID, URL)] {
        guard let live = self.folder(folder), let store = store(holding: folder) else { return [] }
        let rows = rows(in: folder)
        let current = Set(kept().compactMap { store.owner(of: $0)?.rawValue })
        let plan = LiveFolderRows.plan(
            listing, rows: rows.map { LiveFolderRow(id: $0.tab.id.rawValue, url: $0.url) }, folder: live,
            repository: repository, keeping: current, at: now)
        var edits: [TabEdit] = []
        var inserted: [(ContentID, URL)] = []
        if !plan.removed.isEmpty { edits.append(.removeItems(plan.removed.map { .tab(TabID($0)) })) }
        for (id, title) in plan.retitled where !plan.removed.contains(id) {
            guard let row = rows.first(where: { $0.tab.id.rawValue == id }), let content = row.tab.contents.first,
                content.title != title
            else { continue }
            edits.append(.setSavedAddress(content.id, content.address ?? row.url, title: title))
        }
        let removed = Set(plan.removed.map { ItemID.tab(TabID($0)) })
        var order = store.items(in: .folder(folder)).filter { !removed.contains($0) }
        var top = 0
        var last: [UUID: ItemID] = [:]
        for item in plan.inserted {
            let id = UUID()
            var index = top
            if let anchor = plan.anchors[item.url], let at = order.firstIndex(of: last[anchor] ?? .tab(TabID(anchor))) {
                index = at + 1
                last[anchor] = .tab(TabID(id))
            } else {
                top += 1
            }
            order.insert(.tab(TabID(id)), at: index)
            let content = Content(id: ContentID(id), address: item.url, title: item.title)
            edits.append(
                .insertTab(
                    Tab(id: TabID(id), contents: [content], liveLink: item.url), into: .folder(folder), at: index))
            inserted.append((content.id, item.url))
        }
        guard !edits.isEmpty, (try? store.commit(edits)) != nil else { return [] }
        return inserted
    }

    private func choose(in folder: FolderID, _ change: (inout ManagedFolderChoices) -> Void) {
        guard let store = store(holding: folder), let record = store.folder(folder) else { return }
        var choices = record.choices ?? ManagedFolderChoices()
        change(&choices)
        _ = try? store.commit(.setFolderChoices(folder, to: choices))
    }
}
