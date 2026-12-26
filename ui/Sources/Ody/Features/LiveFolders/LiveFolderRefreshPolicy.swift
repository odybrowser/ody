import Foundation

package enum LiveFolderRefreshPolicy {
    package static let spacing: TimeInterval = 10
    package static let retryDelay: TimeInterval = 60

    package static func replaces(
        running profile: UUID, waitingToRetry: Bool, with requested: UUID, manual: Bool
    ) -> Bool {
        manual || waitingToRetry || profile != requested
    }

    package static func isStale(
        started profile: UUID, filters: Set<GitHubPullRequestFilter>?, now folder: GitHubLiveFolder?
    )
        -> Bool
    {
        guard let folder, folder.profileID == profile else { return true }
        return filters.map { $0 != folder.enabledFilters } ?? false
    }

    package static func delay(since lastFetch: Date?, manual: Bool, now: Date) -> TimeInterval {
        guard !manual, let lastFetch else { return 0 }
        return max(0, min(spacing, spacing + lastFetch.timeIntervalSince(now)))
    }

    package static func retries(after error: GitHubFolderError, attempt: Int, persistentFailure: Bool) -> Bool {
        guard attempt == 0, !persistentFailure else { return false }
        if case .singleSignOn = error { return false }
        return true
    }
}
