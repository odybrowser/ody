import Foundation

package enum LiveFolderRefreshPolicy {
    package static let spacing: TimeInterval = 10
    package static let retryDelay: TimeInterval = 60

    package static func replaces(
        running profile: UUID, waitingToRetry: Bool, with requested: UUID, manual: Bool
    ) -> Bool {
        manual || waitingToRetry || profile != requested
    }

    package static func isStale(started: LiveFolder, read: Bool, now folder: LiveFolder?) -> Bool {
        guard let folder, folder.profileID == started.profileID, folder.source == started.source else { return true }
        return read && !started.readsLike(folder)
    }

    package static func delay(since lastFetch: Date?, manual: Bool, now: Date) -> TimeInterval {
        guard !manual, let lastFetch else { return 0 }
        return max(0, min(spacing, spacing + lastFetch.timeIntervalSince(now)))
    }

    package static func retries(after error: LiveFolderError, attempt: Int, persistentFailure: Bool) -> Bool {
        guard attempt == 0, !persistentFailure else { return false }
        switch error {
        case .singleSignOn, .notAFeed: return false
        case .signedOut, .unavailable: return true
        }
    }
}
