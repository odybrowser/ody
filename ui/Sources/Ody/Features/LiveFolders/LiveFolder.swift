import Foundation

package struct LiveFolder: Hashable {
    package let profileID: UUID
    package let source: LiveFolderSource
    package var hidden: Set<URL> = []
    package var filters: Set<String>?
    package var hiddenRepositories: Set<String>?
    package var interval: LiveFolderFetchInterval?
    package var drafts: Bool?
    package var address: URL?
    package var limit: FeedItemLimit?
    package var age: FeedAge?
    package var lastFetch: Date?
    package var failedSince: Date?
    package var error: LiveFolderError?
    package var listing: LiveFolderListing?

    package init(profileID: UUID, source: LiveFolderSource = .gitHubPullRequests) {
        self.profileID = profileID
        self.source = source
    }

    package func includesRepository(_ name: String) -> Bool {
        hiddenRepositories?.contains(name.lowercased()) != true
    }

    package mutating func toggleRepository(_ name: String) {
        var hidden = hiddenRepositories ?? []
        hidden.formSymmetricDifference([name.lowercased()])
        hiddenRepositories = hidden
    }

    package var enabledFilters: Set<GitHubPullRequestFilter> {
        filters.map { Set($0.compactMap(GitHubPullRequestFilter.init(rawValue:))) }
            ?? Set(GitHubPullRequestFilter.allCases)
    }

    package var issueFilters: Set<GitHubIssueFilter> {
        filters.map { Set($0.compactMap(GitHubIssueFilter.init(rawValue:))) } ?? GitHubIssueFilter.standard
    }

    package var fetchInterval: LiveFolderFetchInterval { interval ?? .standard }

    package var includesDrafts: Bool { drafts ?? true }

    package var itemLimit: FeedItemLimit { limit ?? .standard }

    package var maxAge: FeedAge { age ?? .allTime }

    package func readsLike(_ other: LiveFolder) -> Bool {
        guard source == other.source else { return false }
        return switch source {
        case .gitHubPullRequests: enabledFilters == other.enabledFilters
        case .gitHubIssues: issueFilters == other.issueFilters
        case .feed: address == other.address && itemLimit == other.itemLimit && maxAge == other.maxAge
        }
    }

    package var hasPersistentFailure: Bool {
        guard let failedSince, let lastFetch else { return false }
        return lastFetch.timeIntervalSince(failedSince) > 30
    }

    package var warning: LiveFolderWarning? {
        guard let error, error.isLasting || hasPersistentFailure else { return nil }
        return error.warning(for: source, address: address)
    }
}
