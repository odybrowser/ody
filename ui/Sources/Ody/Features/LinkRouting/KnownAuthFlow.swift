import Foundation

package enum KnownAuthFlow {
    private static let signInLabels: Set = [
        "myaccount", "profile", "account", "accounts", "signin", "user", "email", "secure", "login", "id", "auth",
    ]

    package static func isKnown(_ target: URL, from source: URL, registrableDomain: (String) -> String?) -> Bool {
        let host = target.host
        let path = target.pathComponents
        let labels = hostLabels(of: target)
        let domain = host.flatMap(registrableDomain)
        let hasOAuthPath = path.contains { $0.hasPrefix("oauth") }
        let rules = [
            domain != nil && domain == source.host.flatMap(registrableDomain)
                && (path.contains("login") || !signInLabels.isDisjoint(with: labels)),
            source.host != nil && labels.first == "console" && labels.dropFirst().elementsEqual(hostLabels(of: source)),
            host == "accounts.google.com",
            host == "appleid.apple.com" && path.dropFirst().first == "auth",
            host?.contains("oauth") == true || hasOAuthPath,
            domain == "okta.com",
            domain == "google.com" && path.last == "acs",
            host == "login.microsoftonline.com" && hasOAuthPath || host == "login.live.com" && path.last == "post.srf",
            source.host?.hasSuffix(".atlassian.net") == true
                && target.absoluteString.hasPrefix("https://id.atlassian.com/login"),
        ]
        return rules.contains(true)
    }

    private static func hostLabels(of url: URL) -> [String] {
        url.host?.split(separator: ".").map(String.init) ?? []
    }
}
