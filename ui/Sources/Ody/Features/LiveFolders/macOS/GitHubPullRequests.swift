import Foundation
import ODK
import OdyLiveFolders

enum GitHubPullRequests {
    static let github = URL(string: "https://github.com")!

    @MainActor
    static func fetch(
        _ filters: Set<GitHubPullRequestFilter>, shown: [GitHubPullRequest], in context: any BrowserContext
    ) async throws -> [GitHubPullRequest] {
        let searches = GitHubPullRequestSearch.all(for: filters, initial: shown.isEmpty)
        var reader = Reader(context: context)
        var results = GitHubPullRequestResults()
        for search in searches {
            let open = try await reader.read(search, open: true, pages: GitHubPullRequestSearch.pageLimit)
            results.add(open.requests, from: search.source, complete: open.complete)
        }
        let unsettled = results.unsettled(among: shown)
        for search in searches where unsettled.contains(where: search.mayHold) {
            let closed = try await reader.read(search, open: false, pages: 1)
            results.close(closed.requests, from: search.source, among: unsettled)
        }
        results.keep(shown)
        return results.requests
    }

    @MainActor
    private struct Reader {
        let context: any BrowserContext
        var legacy = false

        mutating func read(_ search: GitHubPullRequestSearch, open: Bool, pages: Int) async throws -> (
            requests: [GitHubPullRequest], complete: Bool
        ) {
            var requests: [GitHubPullRequest] = []
            var seen = Set<URL>()
            for number in 1...pages {
                let page = try await page(number, of: search, open: open)
                let fresh = page.requests.filter { seen.insert($0.url).inserted }
                requests += fresh
                if !page.hasNext { return (requests, true) }
                if fresh.isEmpty { break }
            }
            return (requests, false)
        }

        private mutating func page(_ number: Int, of search: GitHubPullRequestSearch, open: Bool) async throws -> Page {
            try Task.checkCancellation()
            var address = search.address(page: number, open: open, legacy: legacy)
            guard var response = await context.loadDocument(at: address) else { throw GitHubFolderError.unavailable }
            if !legacy, response.url.host == github.host,
                response.status == 404 || (response.status == 200 && response.url.path == "/pulls")
            {
                try Task.checkCancellation()
                legacy = true
                address = search.address(page: number, open: open, legacy: true)
                guard let reissued = await context.loadDocument(at: address) else {
                    throw GitHubFolderError.unavailable
                }
                response = reissued
            }
            try Task.checkCancellation()
            return try await parse(response, path: address.path, page: number)
        }
    }
}
