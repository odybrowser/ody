import Foundation

package enum GitHubIssueFilter: String, Codable, CaseIterable, Sendable {
    case assignedToMe, createdByMe

    package static let standard: Set<Self> = [.assignedToMe]

    package var title: String {
        switch self {
        case .createdByMe: "Created by Me"
        case .assignedToMe: "Assigned to Me"
        }
    }

    var qualifier: String {
        switch self {
        case .createdByMe: "author:@me"
        case .assignedToMe: "assignee:@me"
        }
    }
}

package enum GitHubIssueSearch {
    package static let pageLimit = 10
    package static let pageSize = 25
    package static let path = "/issues/assigned"

    package static func query(for filters: Set<GitHubIssueFilter>) -> String {
        let people = GitHubIssueFilter.allCases.filter(filters.contains).map(\.qualifier).joined(separator: " OR ")
        return "is:issue is:open archived:false sort:updated-desc (\(people))"
    }

    package static func address(for filters: Set<GitHubIssueFilter>, page: Int) -> URL {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "github.com"
        address.path = path
        address.queryItems = [URLQueryItem(name: "q", value: query(for: filters))]
        if page > 1 { address.queryItems?.append(URLQueryItem(name: "page", value: String(page))) }
        return address.url!
    }

    package static func item(repository: String, number: Int, title: String, author: String?) -> LiveFolderItem? {
        let names = repository.split(separator: "/", omittingEmptySubsequences: false)
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        guard names.count == 2, number > 0, !title.isEmpty,
            names.allSatisfy({
                !$0.isEmpty && $0 != "." && $0 != ".." && $0.unicodeScalars.allSatisfy(allowed.contains)
            }),
            let url = URL(string: "https://github.com/\(repository)/issues/\(number)")
        else { return nil }
        let author = author?.trimmingCharacters(in: .whitespacesAndNewlines)
        return LiveFolderItem(
            url: url, title: title, subtitle: author?.isEmpty == false ? author : nil, group: repository)
    }

    package static func kept(
        _ found: [LiveFolderItem], complete: Bool, shown: [LiveFolderItem]
    ) -> [LiveFolderItem] {
        guard !complete else { return found }
        let links = Set(found.map(\.url))
        return found + shown.filter { !links.contains($0.url) }
    }
}
