import Foundation

package struct GitHubPullRequestResults {
    package private(set) var requests: [GitHubPullRequest] = []
    package private(set) var isComplete = true
    private var indexes: [URL: Int] = [:]

    package init() {}

    package mutating func add(
        _ found: [GitHubPullRequest], from source: GitHubPullRequest.Source, complete: Bool = true
    ) {
        if !complete { isComplete = false }
        for var request in found {
            if let index = indexes[request.url] {
                requests[index].sources?.insert(source)
            } else {
                request.sources = [source]
                indexes[request.url] = requests.count
                requests.append(request)
            }
        }
    }

    package func unsettled(among shown: [GitHubPullRequest]) -> [GitHubPullRequest] {
        shown.filter { indexes[$0.url] == nil && !$0.isClosed }
    }

    package mutating func close(
        _ found: [GitHubPullRequest], from source: GitHubPullRequest.Source, among unsettled: [GitHubPullRequest]
    ) {
        let links = Set(unsettled.map(\.url))
        add(found.filter { $0.isClosed && $0.updatedAt != nil && links.contains($0.url) }, from: source)
    }

    package mutating func keep(_ shown: [GitHubPullRequest]) {
        for var request in shown where indexes[request.url] == nil && (request.isClosed || !isComplete) {
            request.lastModified = nil
            indexes[request.url] = requests.count
            requests.append(request)
        }
    }
}
