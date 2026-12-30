import Foundation

package struct GitHubPullRequest: Codable, Hashable {
    package enum Status: String, Codable {
        case open, draft, closed, merged
    }

    package enum Source: String, Codable {
        case createdByMe, requestingMyReview, approved, changesRequested
    }

    package let url: URL
    package let title: String
    package var author: String?
    package var status: Status?
    package var updatedAt: Date?
    package var createdByMe: Bool?
    package var sources: Set<Source>?
    package var lastModified: Date?

    package init(
        url: URL, title: String, author: String? = nil, status: Status? = nil, updatedAt: Date? = nil,
        createdByMe: Bool? = nil, sources: Set<Source>? = nil, lastModified: Date? = nil
    ) {
        self.url = url
        self.title = title
        self.author = author
        self.status = status
        self.updatedAt = updatedAt
        self.createdByMe = createdByMe
        self.sources = sources
        self.lastModified = lastModified
    }

    package static func repository(of url: URL) -> String {
        url.path.split(separator: "/").prefix(2).joined(separator: "/")
    }

    package var wasRead: Bool { sources != nil }

    package var isAwaitingMyReview: Bool { sources?.contains(.requestingMyReview) == true }

    package var isClosed: Bool { status == .closed || status == .merged }

    package var isResolved: Bool { isClosed || (createdByMe != true && !isAwaitingMyReview) }

    package func mayAppear(at now: Date) -> Bool {
        switch status {
        case .closed, .merged:
            return updatedAt.map { now.timeIntervalSince($0) < 120 } ?? true
        default:
            if !wasRead || createdByMe == true || isAwaitingMyReview { return true }
            return lastModified.map { now.timeIntervalSince($0) < 900 } ?? true
        }
    }

    package func matches(_ filters: Set<GitHubPullRequestFilter>) -> Bool {
        if createdByMe == true { return filters.contains(.createdByMe) }
        return !wasRead || !filters.isDisjoint(with: [.reviewRequests, .teamReviewRequests])
    }

    package var subtitle: String? {
        let state: String? =
            switch status {
            case .merged: "Merged"
            case .closed: "Closed"
            default: sources?.contains(.approved) == true && !isAwaitingMyReview ? "Approved" : nil
            }
        guard let author else { return state }
        return state.map { "\(author) • \($0)" } ?? author
    }
}

package enum GitHubPullRequestFilter: String, Codable, CaseIterable {
    case createdByMe, reviewRequests, teamReviewRequests

    package var title: String {
        switch self {
        case .createdByMe: "Created by Me"
        case .reviewRequests: "Review Requests"
        case .teamReviewRequests: "Team Review Requests"
        }
    }
}

package enum GitHubFolderError: Error, Codable, Hashable {
    case signedOut, singleSignOn(URL), unavailable

    package var message: String {
        switch self {
        case .signedOut: "Sign back in to GitHub."
        case .singleSignOn: "Login with SSO to unlock this folder"
        case .unavailable: "We’re having trouble connecting to GitHub; click here to see your Pull Requests."
        }
    }

    package var symbol: String {
        if case .singleSignOn = self { return "key" }
        return "exclamationmark.triangle"
    }

    package var destination: URL {
        switch self {
        case .signedOut: URL(string: "https://github.com/login")!
        case .singleSignOn(let url): url
        case .unavailable: URL(string: "https://github.com/pulls")!
        }
    }
}
