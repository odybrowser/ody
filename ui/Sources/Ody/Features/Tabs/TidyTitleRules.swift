import Foundation

package struct TidyTitleRules: Sendable {
    private struct Bundled: Decodable {
        var tidyTitles: [String: TidyTitleConfiguration]
    }

    private let sites: [String: TidyTitleConfiguration]

    package init(data: Data?) {
        sites = data.flatMap { try? JSONDecoder().decode(Bundled.self, from: $0) }?.tidyTitles ?? [:]
    }

    package func tidyTitle(_ title: String?, at url: URL) -> String? {
        guard var host = url.host() else { return nil }
        if host.hasPrefix("www.") { host.removeFirst(4) }
        guard let modifier = sites[host]?.rules.first(where: { $0.match?.matches(url) ?? true })?.title else {
            return nil
        }
        let patterns = modifier.removingPatterns ?? [modifier.removingPattern].compactMap { $0 }
        let tidy =
            modifier.always
            ?? title.map {
                patterns.reduce($0) { $0.replacingOccurrences(of: $1, with: "", options: .regularExpression) }
            }
        guard let tidy, !tidy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return tidy
    }
}
