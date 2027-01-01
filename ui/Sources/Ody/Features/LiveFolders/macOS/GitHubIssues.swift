import Foundation
import ODK
import OdyLiveFolders

enum GitHubIssues {
    struct Page {
        var items: [LiveFolderItem]
        var hasNext: Bool
        var isWhole: Bool
    }

    private struct Embedded: Decodable {
        var payload: [String: Route]

        struct Route: Decodable {
            var results: [Row]?
            var pageInfo: PageInfo?

            private enum Keys: String, CodingKey { case results, pageInfo }

            init(from decoder: Decoder) throws {
                let values = try? decoder.container(keyedBy: Keys.self)
                results = try? values?.decode([Row].self, forKey: .results)
                pageInfo = try? values?.decode(PageInfo.self, forKey: .pageInfo)
            }
        }
        struct Row: Decodable {
            var issue: Issue?

            private enum Keys: String, CodingKey { case issue }

            init(from decoder: Decoder) throws {
                let values = try? decoder.container(keyedBy: Keys.self)
                issue = (try? values?.decode(Issue.self, forKey: .issue)) ?? (try? Issue(from: decoder))
            }
        }
        struct Issue: Decodable {
            var number: Int
            var title: String
            var repoNameWithOwner: String
            var author: Author?

            struct Author: Decodable {
                var login: String?
                var displayLogin: String?
            }
        }
        struct PageInfo: Decodable { var totalPages: Int }
    }

    @MainActor
    static func fetch(
        _ filters: Set<GitHubIssueFilter>, shown: [LiveFolderItem], in context: any BrowserContext
    ) async throws -> [LiveFolderItem] {
        guard !filters.isEmpty else { return [] }
        var found: [LiveFolderItem] = []
        var seen = Set<URL>()
        var complete = false
        var whole = true
        for number in 1...GitHubIssueSearch.pageLimit {
            try Task.checkCancellation()
            let address = GitHubIssueSearch.address(for: filters, page: number)
            guard let response = await context.loadDocument(at: address) else { throw LiveFolderError.unavailable }
            try Task.checkCancellation()
            let page = try await parse(response, page: number)
            let fresh = page.items.filter { seen.insert($0.url).inserted }
            found += fresh
            complete = !page.hasNext
            whole = whole && page.isWhole
            if complete || fresh.isEmpty { break }
        }
        return GitHubIssueSearch.kept(found, complete: complete && whole, shown: shown)
    }

    static func parse(_ response: ProfileDocument, page: Int) async throws -> Page {
        let document = try GitHubPage.document(
            response, path: GitHubIssueSearch.path, missingMeansSignedOut: true)
        _ = try GitHubPage.login(in: document)
        for json in try GitHubPage.embedded(in: document, naming: ["pageInfo"]) {
            guard let routes = try? JSONDecoder().decode(Embedded.self, from: json).payload.values else { continue }
            for route in routes {
                guard let results = route.results, let total = route.pageInfo?.totalPages, total >= 0 else {
                    continue
                }
                let items = results.compactMap { row in
                    row.issue.flatMap {
                        GitHubIssueSearch.item(
                            repository: $0.repoNameWithOwner, number: $0.number, title: $0.title,
                            author: $0.author.flatMap { $0.login ?? $0.displayLogin })
                    }
                }
                guard results.isEmpty || !items.isEmpty else { continue }
                return Page(items: items, hasNext: page < total, isWhole: items.count == results.count)
            }
        }
        let links = try document.nodes(forXPath: "//a[@data-testid='issue-listitem-title-link'][@href]")
        let items = try links.compactMap { node -> LiveFolderItem? in
            guard let element = node as? XMLElement, let href = element.attribute(forName: "href")?.stringValue,
                let url = URL(string: href, relativeTo: GitHubPage.github)?.absoluteURL, url.scheme == "https",
                url.host == "github.com", url.user == nil, url.password == nil, url.port == nil
            else { return nil }
            let parts = url.path.split(separator: "/")
            guard parts.count == 4, parts[2] == "issues", let number = Int(parts[3]) else { return nil }
            let author = try element.nodes(
                forXPath: "ancestor::li[1]//*[@data-testid='author-filter-link']/@data-hovercard-url"
            ).first?.stringValue?.split(separator: "/").dropFirst().first.map(String.init)
            return GitHubIssueSearch.item(
                repository: "\(parts[0])/\(parts[1])", number: number, title: element.stringValue ?? "",
                author: author)
        }
        guard !items.isEmpty else { throw LiveFolderError.unavailable }
        return Page(
            items: items, hasNext: links.count >= GitHubIssueSearch.pageSize, isWhole: items.count == links.count)
    }
}
