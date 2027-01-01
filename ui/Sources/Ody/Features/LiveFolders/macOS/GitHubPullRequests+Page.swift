import Foundation
import ODK
import OdyLiveFolders

extension GitHubPullRequests {
    struct Page {
        var requests: [GitHubPullRequest]
        var hasNext: Bool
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

    static func parse(_ response: ProfileDocument, path: String, page: Int) async throws -> Page {
        let document = try GitHubPage.document(response, path: path)
        let next = try document.nodes(
            forXPath: "//a[@rel='next' or contains(concat(' ',normalize-space(@class),' '),' next_page ')][@href]")
        var content: Payload.Content?
        var hasDashboardLayout = false
        for json in try GitHubPage.embedded(
            in: document, naming: ["pullsDashboardSurfaceContentRoute", "pullsDashboardSurfaceLayoutRoute"])
        {
            let envelope = try JSONDecoder().decode(Embedded.self, from: json)
            let layout = envelope.payload.pullsDashboardSurfaceLayoutRoute
            if layout != nil { hasDashboardLayout = true }
            if let org = layout?.sso?.sso_organizations?.first ?? layout?.sso_organizations?.first,
                let sso = GitHubPage.ssoURL("/orgs/\(org.login)/sso")
            {
                throw LiveFolderError.singleSignOn(sso)
            }
            if let route = envelope.payload.pullsDashboardSurfaceContentRoute { content = route }
        }
        let login = try GitHubPage.login(in: document)
        if let content {
            guard let total = content.pageInfo?.totalPages, total >= 0 else { throw LiveFolderError.unavailable }
            let requests: [GitHubPullRequest] = try content.results.compactMap { result in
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
            return Page(requests: requests, hasNext: page < total)
        }
        guard !hasDashboardLayout, path == "/pulls" else { throw LiveFolderError.unavailable }
        let body = String(decoding: response.body, as: UTF8.self)
            .replacing("<svg", with: "<img").replacing("</svg>", with: "")
            .replacing("<relative-time", with: "<span data-relative-time")
            .replacing("</relative-time>", with: "</span>")
        let listing = try XMLDocument(
            data: Data(body.utf8), options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever])
        let links = try listing.nodes(
            forXPath: "//a[@data-hovercard-type='pull_request' or starts-with(@id,'issue_')][@href]")
        let items = try links.compactMap { node -> GitHubPullRequest? in
            guard let element = node as? XMLElement, let href = element.attribute(forName: "href")?.stringValue else {
                return nil
            }
            var item = try row(path: href, title: element.stringValue ?? "")
            let line = "ancestor::*[starts-with(@id,'issue_')][1]"
            func first(_ path: String) throws -> String? { try element.nodes(forXPath: line + path).first?.stringValue }
            item.author = try first("//a[@data-hovercard-type='user']")?.trimmingCharacters(in: .whitespacesAndNewlines)
            item.createdByMe = item.author == login
            item.updatedAt = try first("//*[@data-relative-time]/@datetime").flatMap {
                try? Date($0, strategy: .iso8601)
            }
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
        if items.isEmpty {
            let empty = try document.nodes(
                forXPath: "//*[contains(concat(' ',normalize-space(@class),' '),' blankslate ')]")
            let list = try document.nodes(
                forXPath: """
                    //*[@id='js-issues-toolbar' or contains(concat(' ',normalize-space(@class),' '),' js-navigation-container ')
                    or contains(concat(' ',normalize-space(@class),' '),' js-active-navigation-container ')
                    or contains(concat(' ',normalize-space(@class),' '),' table-list-header-toggle ')]
                    """)
            guard !list.isEmpty, !empty.isEmpty, next.isEmpty else { throw LiveFolderError.unavailable }
        }
        return Page(requests: items, hasNext: !next.isEmpty)
    }

    private static func row(path: String, title: String) throws -> GitHubPullRequest {
        guard let url = URL(string: path, relativeTo: GitHubPage.github)?.absoluteURL, url.scheme == "https",
            url.host == "github.com",
            url.user == nil, url.password == nil, url.port == nil, url.query == nil, url.fragment == nil
        else { throw LiveFolderError.unavailable }
        let parts = url.path.split(separator: "/")
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard parts.count == 4, parts[2] == "pull", (Int(parts[3]) ?? 0) > 0, !title.isEmpty else {
            throw LiveFolderError.unavailable
        }
        return GitHubPullRequest(url: url, title: title)
    }
}
