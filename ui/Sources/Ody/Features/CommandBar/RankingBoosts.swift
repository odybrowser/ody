import Foundation

enum RankingBoosts {
    static func boosts(
        for candidate: RankingCandidate, query: String, commandUsage: [String: CommandUsage]
    ) -> [RankingBoost] {
        if case .command(let command) = candidate.source {
            return commandBoosts(command, query: query, usage: commandUsage[command.id])
        }
        var result: [RankingBoost] = []
        if let tab = candidate.tab {
            if candidate.value(.lastNavigated) < 3600 { result.append(.veryRecentTabOrDocumentBoost) }
            if !query.isEmpty, let custom = tab.customTitle?.lowercased(), !custom.isEmpty, custom.hasPrefix(query) {
                result.append(.customTitlePrefix)
            }
        }
        guard !query.isEmpty else { return result }
        guard candidate.isNavigation else { return result + searchBoosts(candidate, query: query) }
        guard let url = candidate.url else { return result }
        return result + addressBoosts(candidate, url: url, query: query)
    }

    private static func commandBoosts(_ command: RankingCommand, query: String, usage: CommandUsage?) -> [RankingBoost]
    {
        guard !query.isEmpty else { return [] }
        var result: [RankingBoost] = []
        if command.searchableProperties.contains(query) { result.append(.exactHotWord) }
        if query.count >= 3, command.searchableProperties.contains(where: { $0.hasPrefix(query) }) {
            result.append(.typeTravelPrefixForLongQuery)
        }
        if (usage?.executed.count ?? 0) > 1 { result.append(.recentlyUseTypeTravel) }
        return result
    }

    private static func searchBoosts(_ candidate: RankingCandidate, query: String) -> [RankingBoost] {
        var result: [RankingBoost] = []
        if candidate.kind != .searchWhatYouTyped, candidate.title == query || candidate.title.hasPrefix(query) {
            result.append(.autocompleteSearchOnly)
        }
        if candidate.values[.chromiumRank] == 1, TextMatch.isSearchOperator(query) {
            result.append(.chromiumSpecialSearchFunction)
        }
        return result
    }

    private static func addressBoosts(_ candidate: RankingCandidate, url: URL, query: String) -> [RankingBoost] {
        var result: [RankingBoost] = []
        let address = ReadableAddress.key(url)
        let completes = candidate.kind == .urlWhatYouTyped ? candidate.title : address
        if completes == query || completes.hasPrefix(query) { result.append(.autocompleteDefault) }
        guard query != "arc://", !query.hasPrefix("arc://") else { return result }
        let isExact = ReadableAddress.text(query) == address || query == url.absoluteString
        let slashes = CharacterSet(charactersIn: "/")
        let prefix = query.trimmingCharacters(in: slashes)
        let isBase =
            candidate.kind != .navSuggest && url.query() == nil && url.path().trimmingCharacters(in: slashes).isEmpty
            && (url.absoluteString.hasPrefix(prefix) || address.hasPrefix(prefix))
        if isExact, isBase, !candidate.isTab { result.append(.exactBaseDomain) }
        if isExact, candidate.isTab || !isBase { result.append(.exactURL) }
        if isBase, candidate.isTab || !isExact { result.append(.baseDomain) }
        return result
    }
}
