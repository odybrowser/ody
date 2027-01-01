import Foundation

package enum LiveFolderError: Error, Codable, Hashable, Sendable {
    case signedOut, singleSignOn(URL), unavailable, notAFeed

    package var isLasting: Bool { self != .unavailable }

    package func warning(for source: LiveFolderSource, address: URL?) -> LiveFolderWarning {
        let home =
            switch source {
            case .gitHubPullRequests: URL(string: "https://github.com/pulls")!
            case .gitHubIssues: URL(string: "https://github.com/issues/assigned")!
            case .feed: address ?? URL(string: "about:blank")!
            }
        switch self {
        case .signedOut:
            return LiveFolderWarning(
                symbol: "exclamationmark.triangle", message: "Sign back in to GitHub.",
                destination: URL(string: "https://github.com/login")!)
        case .singleSignOn(let url):
            return LiveFolderWarning(
                symbol: "key", message: "Login with SSO to unlock this folder", destination: url)
        case .unavailable:
            let message =
                source == .feed
                ? "We’re having trouble loading this feed; click here to open it."
                : "We’re having trouble connecting to GitHub; click here to see your \(source.title)."
            return LiveFolderWarning(symbol: "exclamationmark.triangle", message: message, destination: home)
        case .notAFeed:
            return LiveFolderWarning(
                symbol: "exclamationmark.triangle",
                message: "This address has no RSS or Atom feed; click here to open it.", destination: home)
        }
    }
}

package struct LiveFolderWarning: Hashable, Sendable {
    package let symbol: String
    package let message: String
    package let destination: URL
}
