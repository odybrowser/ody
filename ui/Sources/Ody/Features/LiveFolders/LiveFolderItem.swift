import Foundation

package struct LiveFolderItem: Hashable, Sendable {
    package let url: URL
    package var title: String
    package var subtitle: String?
    package var group: String?

    package init(url: URL, title: String, subtitle: String? = nil, group: String? = nil) {
        self.url = url
        self.title = title
        self.subtitle = subtitle
        self.group = group
    }
}

package enum LiveFolderListing: Hashable {
    case pullRequests([GitHubPullRequest])
    case items([LiveFolderItem])

    package var pullRequests: [GitHubPullRequest] {
        if case .pullRequests(let requests) = self { requests } else { [] }
    }

    package var items: [LiveFolderItem] {
        if case .items(let items) = self { items } else { [] }
    }

    package var links: [URL] {
        switch self {
        case .pullRequests(let requests): requests.map(\.url)
        case .items(let items): items.map(\.url)
        }
    }

    package func subtitle(of link: URL) -> String? {
        switch self {
        case .pullRequests(let requests): requests.first { $0.url == link }?.subtitle
        case .items(let items): items.first { $0.url == link }?.subtitle
        }
    }

    package func visible(in folder: LiveFolder, shown: Set<URL>, at now: Date) -> [LiveFolderItem] {
        switch self {
        case .pullRequests(let requests):
            requests.filter {
                folder.includesRepository(GitHubPullRequest.repository(of: $0.url))
                    && !folder.hidden.contains($0.url) && $0.matches(folder.enabledFilters)
                    && (folder.includesDrafts || $0.status != .draft) && $0.mayAppear(at: now)
                    && (!$0.isResolved || shown.contains($0.url))
            }
            .map { LiveFolderItem(url: $0.url, title: $0.title) }
        case .items(let items):
            items.filter { item in
                !folder.hidden.contains(item.url) && item.group.map(folder.includesRepository) != false
            }
        }
    }
}

package struct LiveFolderRead: Hashable {
    package var listing: LiveFolderListing
    package var title: String?
    package var site: URL?
    package var offered: Set<URL>?

    package init(listing: LiveFolderListing, title: String? = nil, site: URL? = nil, offered: Set<URL>? = nil) {
        self.listing = listing
        self.title = title
        self.site = site
        self.offered = offered
    }
}
