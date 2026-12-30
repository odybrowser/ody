import Foundation

package struct GitHubLiveFolder: Codable, Hashable {
    package let profileID: UUID
    package var hidden: Set<URL> = []
    package var lastFetch: Date?
    package var failedSince: Date?
    package var error: GitHubFolderError?
    package var filters: Set<GitHubPullRequestFilter>?
    package var fetchedRequests: [GitHubPullRequest]?
    package var hiddenRepositories: Set<String>?
    package var interval: LiveFolderFetchInterval?
    package var drafts: Bool?

    package init(profileID: UUID) { self.profileID = profileID }

    package func includesRepository(_ name: String) -> Bool {
        hiddenRepositories?.contains(name.lowercased()) != true
    }

    package mutating func toggleRepository(_ name: String) {
        var hidden = hiddenRepositories ?? []
        hidden.formSymmetricDifference([name.lowercased()])
        hiddenRepositories = hidden
    }

    package var enabledFilters: Set<GitHubPullRequestFilter> {
        get { filters ?? Set(GitHubPullRequestFilter.allCases) }
        set { filters = newValue }
    }

    package var fetchInterval: LiveFolderFetchInterval { interval ?? .standard }

    package var includesDrafts: Bool { drafts ?? true }

    package var hasPersistentFailure: Bool {
        guard let failedSince, let lastFetch else { return false }
        return lastFetch.timeIntervalSince(failedSince) > 30
    }

    package var warning: GitHubFolderError? {
        switch error {
        case .signedOut, .singleSignOn: error
        case .unavailable: hasPersistentFailure ? error : nil
        case nil: nil
        }
    }
}
