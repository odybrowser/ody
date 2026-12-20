import DevKit
import Foundation

/// Arc's `PullRequest` live item, with the fields its folder reads.
struct GitHubPullRequest: Codable, Hashable {
    enum Status: String, Codable {
        case open, draft, closed, merged
    }

    /// The searches Arc's `FetchType` names.
    enum Source: String, Codable {
        case createdByMe, requestingMyReview, approved, changesRequested
    }

    let url: URL
    let title: String
    var author: String?
    var status: Status?
    /// GitHub's `updatedAt`, which Arc takes as the date a PR was closed or merged.
    var updatedAt: Date?
    var createdByMe: Bool?
    var sources: Set<Source>?
    /// Arc's `LiveItem.lastModified`: when a refresh first saw the PR, or saw it change.
    var lastModified: Date?

    static func repository(of url: URL) -> String {
        url.path.split(separator: "/").prefix(2).joined(separator: "/")
    }

    /// Arc's parsers leave `isAwaitingMyReview` false; a PR its review-request search returns is the only source
    /// left for it, so this reads that search.
    var isAwaitingMyReview: Bool { sources?.contains(.requestingMyReview) == true }

    /// As Arc's `isResolved`: such a PR is never added, only kept while it already has a row.
    var isResolved: Bool {
        switch status {
        case .closed, .merged: true
        default: createdByMe != true && !isAwaitingMyReview
        }
    }

    /// As Arc's `mayAppearInSidebar`: two minutes from GitHub's date for a closed or merged PR, fifteen from the
    /// last change Ody saw for one that is neither yours nor waiting for your review.
    func mayAppear(at now: Date) -> Bool {
        switch status {
        case .closed, .merged:
            return updatedAt.map { now.timeIntervalSince($0) < 120 } ?? true
        default:
            if createdByMe == true || isAwaitingMyReview { return true }
            return lastModified.map { now.timeIntervalSince($0) < 900 } ?? true
        }
    }

    /// Ody's own: Arc's filter predicate wasn't traced, so a PR of yours follows Created by Me and any other the
    /// review filters.
    func matches(_ filters: Set<GitHubPullRequestFilter>) -> Bool {
        if createdByMe == true { return filters.contains(.createdByMe) }
        return !filters.isDisjoint(with: [.reviewRequests, .teamReviewRequests])
    }

    /// As Arc's PR row: the author, then Merged, Closed, or Approved for a PR no longer waiting for your review.
    var subtitle: String? {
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

enum GitHubPullRequestFilter: String, Codable, CaseIterable {
    case createdByMe, reviewRequests, teamReviewRequests

    var title: String {
        switch self {
        case .createdByMe: "Created by Me"
        case .reviewRequests: "Review Requests"
        case .teamReviewRequests: "Team Review Requests"
        }
    }
}

enum GitHubFolderError: Error, Codable, Hashable {
    case signedOut, singleSignOn(URL), unavailable

    var message: String {
        switch self {
        case .signedOut: "Sign back in to GitHub."
        case .singleSignOn: "Login with SSO to unlock this folder"
        case .unavailable: "We’re having trouble connecting to GitHub; click here to see your Pull Requests."
        }
    }

    var symbol: String {
        if case .singleSignOn = self { return "key" }
        return "exclamationmark.triangle"
    }

    var destination: URL {
        switch self {
        case .signedOut: URL(string: "https://github.com/login")!
        case .singleSignOn(let url): url
        case .unavailable: URL(string: "https://github.com/pulls")!
        }
    }
}

enum GitHubPullRequests {
    private static let github = URL(string: "https://github.com")!

    /// As Arc's refresh: one page of each search over the last 14 days, closed and merged PRs included. A folder with
    /// no rows yet asks only for yours and your review requests.
    @MainActor
    static func fetch(_ filters: Set<GitHubPullRequestFilter>, initial: Bool, in context: any BrowserContext)
        async throws -> [GitHubPullRequest]
    {
        var result: [GitHubPullRequest] = []
        var indexes: [URL: Int] = [:]
        var searches: [(view: String, qualifier: String, source: GitHubPullRequest.Source)] = []
        if filters.contains(.createdByMe) { searches.append(("authored", "author:@me involves:@me", .createdByMe)) }
        switch (filters.contains(.reviewRequests), filters.contains(.teamReviewRequests)) {
        case (true, true): searches.append(("reviews", "review-requested:@me", .requestingMyReview))
        case (true, false): searches.append(("reviews", "user-review-requested:@me involves:@me", .requestingMyReview))
        case (false, true): searches.append(("reviews", "team-review-requested-user:@me", .requestingMyReview))
        case (false, false): break
        }
        if !initial {
            searches.append(("involves", "review:approved involves:@me", .approved))
            searches.append(("involves", "review:changes_requested involves:@me", .changesRequested))
        }
        let since = Calendar.current.date(byAdding: .day, value: -14, to: .now) ?? .now
        let day = since.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day())
        for (view, qualifier, source) in searches {
            try Task.checkCancellation()
            var request = URLComponents(url: github, resolvingAgainstBaseURL: false)!
            request.path = "/pulls/" + view
            request.queryItems = [
                URLQueryItem(name: "q", value: "is:pr updated:>=\(day) sort:updated-desc \(qualifier)")
            ]
            guard var response = await context.loadDocument(at: request.url!) else {
                throw GitHubFolderError.unavailable
            }
            // Older dashboards serve these searches at /pulls. Reissue the query if a redirect dropped it.
            if response.url.host == github.host,
                response.status == 404 || (response.status == 200 && response.url.path == "/pulls")
            {
                request.path = "/pulls"
                guard let legacy = await context.loadDocument(at: request.url!) else {
                    throw GitHubFolderError.unavailable
                }
                response = legacy
            }
            for var item in try await parse(response, path: request.path) {
                if let index = indexes[item.url] {
                    result[index].sources?.insert(source)
                } else {
                    item.sources = [source]
                    indexes[item.url] = result.count
                    result.append(item)
                }
            }
        }
        return result
    }

    private struct Payload: Decodable {
        var pullsDashboardSurfaceContentRoute: Content?
        var pullsDashboardSurfaceLayoutRoute: Layout?

        struct Layout: Decodable {
            var sso_organizations: [Organization]?
            var sso: SSO?

            struct SSO: Decodable { var sso_organizations: [Organization]? }

            struct Organization: Decodable {
                let login: String

                init(from decoder: Decoder) throws {
                    let value = try decoder.singleValueContainer()
                    if let name = try? value.decode(String.self) {
                        login = name
                    } else {
                        struct Named: Decodable { let login: String }
                        login = try value.decode(Named.self).login
                    }
                }
            }
        }
        struct Content: Decodable {
            var results: [Row]
            var pageInfo: PageInfo?
        }
        struct Row: Decodable {
            var repoNameWithOwner: String
            var number: Int
            var title: String
            var author: Author?
            var displayState: String?
            var isDraft: Bool?
            var updatedAt: String?

            struct Author: Decodable {
                var login: String?
                var displayLogin: String?
            }
        }
        struct PageInfo: Decodable { var totalPages: Int }
    }

    private struct Embedded: Decodable { var payload: Payload }

    private static func parse(_ response: ProfileDocument, path: String) async throws -> [GitHubPullRequest] {
        guard response.url.scheme == "https", response.url.host == "github.com" else {
            throw GitHubFolderError.unavailable
        }
        if response.status == 401 || (response.status == 200 && response.url.path == "/login") {
            throw GitHubFolderError.signedOut
        }
        if let sso = ssoURL(response.url.absoluteString) { throw GitHubFolderError.singleSignOn(sso) }
        guard response.status == 200, response.url.path == path, !response.body.isEmpty else {
            throw GitHubFolderError.unavailable
        }
        let document = try XMLDocument(
            data: response.body, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])
        if let node = try document.nodes(
            forXPath:
                "//*[@data-testid='global-sso-banner' or contains(concat(' ',normalize-space(@class),' '),' flash ')]//a/@href | //a[starts-with(@href,'/orgs/') and contains(@href,'/sso')]/@href"
        )
        .compactMap({ $0.stringValue.flatMap(ssoURL) }).first {
            throw GitHubFolderError.singleSignOn(node)
        }
        let next = try document.nodes(
            forXPath: "//a[@rel='next' or contains(concat(' ',normalize-space(@class),' '),' next_page ')][@href]")
        var content: Payload.Content?
        var hasDashboardLayout = false
        for script in try document.nodes(forXPath: "//script[@type='application/json']") {
            guard let json = script.stringValue,
                json.contains("\"pullsDashboardSurfaceContentRoute\"")
                    || json.contains("\"pullsDashboardSurfaceLayoutRoute\"")
            else { continue }
            let envelope = try JSONDecoder().decode(Embedded.self, from: Data(json.utf8))
            let layout = envelope.payload.pullsDashboardSurfaceLayoutRoute
            if layout != nil { hasDashboardLayout = true }
            if let org = layout?.sso?.sso_organizations?.first ?? layout?.sso_organizations?.first,
                let sso = ssoURL("/orgs/\(org.login)/sso")
            {
                throw GitHubFolderError.singleSignOn(sso)
            }
            if let route = envelope.payload.pullsDashboardSurfaceContentRoute { content = route }
        }
        let login = try document.nodes(forXPath: "//meta[@name='octolytics-actor-login']/@content").first?.stringValue
        guard let login, !login.isEmpty else {
            let signedOut = try document.nodes(
                forXPath: "//body[contains(concat(' ',normalize-space(@class),' '),' logged-out ')]")
            throw signedOut.isEmpty ? GitHubFolderError.unavailable : GitHubFolderError.signedOut
        }
        if let content {
            guard let total = content.pageInfo?.totalPages, total >= 0 else { throw GitHubFolderError.unavailable }
            // As Arc's dashboard parser, which skips a row without a date.
            return try content.results.compactMap { result in
                guard let updatedAt = result.updatedAt.flatMap({ try? Date($0, strategy: .iso8601) }) else {
                    return nil
                }
                var item = try row(path: "/\(result.repoNameWithOwner)/pull/\(result.number)", title: result.title)
                item.author = result.author.flatMap { $0.login ?? $0.displayLogin }
                item.createdByMe = item.author == login
                item.updatedAt = updatedAt
                item.status =
                    switch result.displayState {
                    case "MERGED": .merged
                    case "CLOSED": .closed
                    case "DRAFT": .draft
                    default: result.isDraft == true ? .draft : .open
                    }
                return item
            }
        }
        // The Inbox also renders a blankslate. Only a legacy results page can use it as an empty search.
        guard !hasDashboardLayout, path == "/pulls" else { throw GitHubFolderError.unavailable }
        let links = try document.nodes(
            forXPath: "//a[@data-hovercard-type='pull_request' or starts-with(@id,'issue_')][@href]")
        let items = try links.compactMap { node -> GitHubPullRequest? in
            guard let element = node as? XMLElement, let href = element.attribute(forName: "href")?.stringValue else {
                return nil
            }
            var item = try row(path: href, title: element.stringValue ?? "")
            // As Arc's legacy list parser: the row's state icon, and its one relative time.
            let line = "ancestor::*[starts-with(@id,'issue_')][1]"
            func first(_ path: String) throws -> String? { try element.nodes(forXPath: line + path).first?.stringValue }
            item.author = try first("//a[@data-hovercard-type='user']")?.trimmingCharacters(in: .whitespacesAndNewlines)
            item.createdByMe = item.author == login
            item.updatedAt = try first("//relative-time/@datetime").flatMap { try? Date($0, strategy: .iso8601) }
            let icon = try first("//*[contains(@class,'octicon-git-')]/@class") ?? ""
            item.status =
                if icon.contains("octicon-git-merge") && !icon.contains("merge-queue") {
                    .merged
                } else if icon.contains("octicon-git-pull-request-closed") {
                    .closed
                } else if icon.contains("octicon-git-pull-request-draft") {
                    .draft
                } else {
                    .open
                }
            return item
        }
        // An unfamiliar page must not empty a folder that was fetched successfully.
        if items.isEmpty {
            let empty = try document.nodes(
                forXPath: "//*[contains(concat(' ',normalize-space(@class),' '),' blankslate ')]")
            let list = try document.nodes(
                forXPath: """
                    //*[@id='js-issues-toolbar' or contains(concat(' ',normalize-space(@class),' '),' js-navigation-container ')
                    or contains(concat(' ',normalize-space(@class),' '),' js-active-navigation-container ')
                    or contains(concat(' ',normalize-space(@class),' '),' table-list-header-toggle ')]
                    """)
            guard !list.isEmpty, !empty.isEmpty, next.isEmpty else { throw GitHubFolderError.unavailable }
        }
        return items
    }

    private static func row(path: String, title: String) throws -> GitHubPullRequest {
        guard let url = URL(string: path, relativeTo: github)?.absoluteURL, url.scheme == "https",
            url.host == "github.com",
            url.user == nil, url.password == nil, url.port == nil, url.query == nil, url.fragment == nil
        else { throw GitHubFolderError.unavailable }
        let parts = url.path.split(separator: "/")
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard parts.count == 4, parts[2] == "pull", (Int(parts[3]) ?? 0) > 0, !title.isEmpty else {
            throw GitHubFolderError.unavailable
        }
        return GitHubPullRequest(url: url, title: title)
    }

    private static func ssoURL(_ href: String) -> URL? {
        guard let url = URL(string: href, relativeTo: github)?.absoluteURL, url.scheme == "https",
            url.host == "github.com",
            url.user == nil, url.password == nil, url.port == nil
        else { return nil }
        let parts = url.path.split(separator: "/")
        return parts.count == 3 && parts.first == "orgs" && parts.last == "sso" ? url : nil
    }
}
