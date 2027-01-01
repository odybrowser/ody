import Foundation

package enum LiveFolderSource: String, CaseIterable, Sendable {
    case gitHubPullRequests, gitHubIssues, feed

    package var title: String {
        switch self {
        case .gitHubPullRequests: "Pull Requests"
        case .gitHubIssues: "Issues"
        case .feed: "Feed"
        }
    }

    package var menuTitle: String {
        switch self {
        case .gitHubPullRequests: "GitHub Pull Requests"
        case .gitHubIssues: "GitHub Issues"
        case .feed: "RSS Feed…"
        }
    }

    package var icon: String {
        switch self {
        case .gitHubPullRequests, .gitHubIssues: "github"
        case .feed: "dot.radiowaves.up.forward"
        }
    }

    package var listsRepositories: Bool { self != .feed }

    package var numberTitle: String? {
        switch self {
        case .gitHubPullRequests: "Copy PR #"
        case .gitHubIssues: "Copy Issue #"
        case .feed: nil
        }
    }
}
