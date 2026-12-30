import Foundation

package struct GitHubPullRequestSearch: Hashable {
    package static let pageLimit = 10

    package let view: String
    package let qualifier: String
    package let source: GitHubPullRequest.Source

    package static func all(for filters: Set<GitHubPullRequestFilter>, initial: Bool) -> [Self] {
        var searches: [Self] = []
        if filters.contains(.createdByMe) {
            searches.append(Self(view: "authored", qualifier: "author:@me involves:@me", source: .createdByMe))
        }
        let reviews: String? =
            switch (filters.contains(.reviewRequests), filters.contains(.teamReviewRequests)) {
            case (true, true): "review-requested:@me"
            case (true, false): "user-review-requested:@me involves:@me"
            case (false, true): "team-review-requested-user:@me"
            case (false, false): nil
            }
        if let reviews { searches.append(Self(view: "reviews", qualifier: reviews, source: .requestingMyReview)) }
        if !initial {
            searches.append(Self(view: "involves", qualifier: "review:approved involves:@me", source: .approved))
            searches.append(
                Self(view: "involves", qualifier: "review:changes_requested involves:@me", source: .changesRequested))
        }
        return searches
    }

    package func query(open: Bool) -> String {
        "is:pr \(open ? "is:open archived:false" : "is:closed") sort:updated-desc \(qualifier)"
    }

    package func address(page: Int, open: Bool, legacy: Bool) -> URL {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "github.com"
        address.path = legacy ? "/pulls" : "/pulls/" + view
        address.queryItems = [URLQueryItem(name: "q", value: query(open: open))]
        if page > 1 { address.queryItems?.append(URLQueryItem(name: "page", value: String(page))) }
        return address.url!
    }

    package func mayHold(_ request: GitHubPullRequest) -> Bool {
        request.createdByMe.map { $0 == (source == .createdByMe) } ?? true
    }
}
