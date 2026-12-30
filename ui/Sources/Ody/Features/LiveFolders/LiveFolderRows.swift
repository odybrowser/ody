import Foundation

package struct LiveFolderRow: Hashable, Sendable {
    package let id: UUID
    package let url: URL

    package init(id: UUID, url: URL) {
        self.id = id
        self.url = url
    }
}

package struct LiveFolderRowPlan: Equatable {
    package var removed: [UUID] = []
    package var retitled: [UUID: String] = [:]
    package var inserted: [GitHubPullRequest] = []
}

package enum LiveFolderRows {
    package static func dated(
        _ requests: [GitHubPullRequest], after cached: [GitHubPullRequest], at now: Date
    ) -> [GitHubPullRequest] {
        let previous = Dictionary(cached.map { ($0.url, $0) }) { first, _ in first }
        return requests.map { request in
            var request = request
            var earlier = previous[request.url]
            let seen = earlier?.lastModified
            earlier?.lastModified = nil
            request.lastModified = earlier == request ? seen ?? now : now
            return request
        }
    }

    package static func remembered(
        _ requests: [GitHubPullRequest], cached: [GitHubPullRequest], kept: Set<URL>
    ) -> [GitHubPullRequest] {
        let fetched = Set(requests.map(\.url))
        return requests + cached.filter { kept.contains($0.url) && !fetched.contains($0.url) }
    }

    package static func plan(
        _ requests: [GitHubPullRequest], rows: [LiveFolderRow], folder: GitHubLiveFolder, repository: String? = nil,
        keeping current: Set<UUID>, at now: Date
    ) -> LiveFolderRowPlan {
        func inScope(_ url: URL) -> Bool {
            repository.map { GitHubPullRequest.repository(of: url).caseInsensitiveCompare($0) == .orderedSame } ?? true
        }
        var plan = LiveFolderRowPlan()
        var existing: [URL: UUID] = [:]
        for row in rows where inScope(row.url) {
            if existing[row.url] == nil { existing[row.url] = row.id } else { plan.removed.append(row.id) }
        }
        let visible = requests.filter {
            inScope($0.url) && folder.includesRepository(GitHubPullRequest.repository(of: $0.url))
                && !folder.hidden.contains($0.url) && $0.matches(folder.enabledFilters)
                && (folder.includesDrafts || $0.status != .draft) && $0.mayAppear(at: now)
                && (!$0.isResolved || existing[$0.url] != nil)
        }
        let urls = Set(visible.map(\.url))
        for row in rows where existing[row.url] == row.id && !urls.contains(row.url) && !current.contains(row.id) {
            plan.removed.append(row.id)
        }
        for request in visible {
            if let id = existing[request.url] {
                plan.retitled[id] = request.title
            } else {
                plan.inserted.append(request)
            }
        }
        return plan
    }
}
