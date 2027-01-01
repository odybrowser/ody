import Foundation
import OdyLiveFolders

struct LegacyGitHubFolder: Codable, Hashable {
    let profileID: UUID
    var hidden: Set<URL> = []
    var lastFetch: Date?
    var failedSince: Date?
    var error: LiveFolderError?
    var filters: Set<GitHubPullRequestFilter>?
    var fetchedRequests: [GitHubPullRequest]?
    var hiddenRepositories: Set<String>?
    var interval: LiveFolderFetchInterval?
    var drafts: Bool?
}
