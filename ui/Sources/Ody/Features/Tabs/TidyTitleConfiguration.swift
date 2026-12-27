import Foundation

package struct TidyTitleConfiguration: Decodable, Sendable {
    package struct TidyTabTitle: Decodable, Sendable {
        package struct URLMatchType: Decodable, Sendable {
            var pathEquals: String?
            var pathContainsRegex: String?
            var fragmentEquals: String?
            var fragmentContainsRegex: String?

            func matches(_ url: URL) -> Bool {
                if let pathEquals { return url.path == pathEquals }
                if let pathContainsRegex {
                    return url.path.range(of: pathContainsRegex, options: .regularExpression) != nil
                }
                if let fragmentEquals { return url.fragment == fragmentEquals }
                if let fragmentContainsRegex {
                    return url.fragment?.range(of: fragmentContainsRegex, options: .regularExpression) != nil
                }
                return true
            }
        }

        package struct TitleModifier: Decodable, Sendable {
            var always: String?
            var removingPattern: String?
            var removingPatterns: [String]?
        }

        var match: URLMatchType?
        var title: TitleModifier
    }

    var siteName: String
    var rules: [TidyTabTitle]
}
