import Foundation

package enum CommandBarRanker {
    package static let maxSuggestions = 15

    package static func rank(_ input: RankingInput) -> [RankedRow] {
        let query = input.query.lowercased()
        var candidates = tabs(in: input) + commands(in: input, query: query) + matches(in: input)
        for index in candidates.indices {
            measure(&candidates[index], query: query)
            candidates[index].boosts = RankingBoosts.boosts(
                for: candidates[index], query: query, commandUsage: input.commandUsage)
        }
        let visitedRanks = Dictionary(
            input.mostVisited.enumerated().map { (ReadableAddress.key($1), Double($0)) }, uniquingKeysWith: min)
        for index in candidates.indices where candidates[index].isNavigation {
            guard let url = candidates[index].url else { continue }
            candidates[index].values[.mostVisitedRank] = visitedRanks[ReadableAddress.key(url)]
            candidates[index].values[.siteEngagementScore] = url.host().flatMap { input.siteEngagement[$0] }
        }
        RankingScore.score(&candidates)
        var rows = RankingOrder.dedup(candidates).sorted { $0.score > $1.score }
        RankingOrder.applyPostSortRules(&rows, query: input.query, lastPick: input.lastPick, now: input.now)
        return rows.prefix(maxSuggestions).map(\.row)
    }

    private static func tabs(in input: RankingInput) -> [RankingCandidate] {
        input.tabs.enumerated().compactMap { index, tab in
            guard !tab.isInOtherSpace,
                tab.title.localizedStandardContains(input.query)
                    || tab.url.absoluteString.localizedStandardContains(input.query)
            else { return nil }
            var candidate = RankingCandidate(row: .tab(index), source: .tab(tab))
            candidate.values[.lastNavigated] = tab.viewedAt.map { input.now.timeIntervalSince($0) }
            candidate.values[.saveLevel] = tab.saveLevel.map(Double.init)
            return candidate
        }
    }

    private static func commands(in input: RankingInput, query: String) -> [RankingCandidate] {
        let tokens = query.components(separatedBy: " ").filter { !$0.isEmpty }
        return input.commands.enumerated().compactMap { index, command in
            guard command.matches(lowercaseQuery: query, queryTokens: tokens) else { return nil }
            var candidate = RankingCandidate(row: .command(index), source: .command(command))
            if command.bump != 0 { candidate.values[.typeTravelCandidateBump] = command.bump }
            if let usage = input.commandUsage[command.id] {
                candidate.values[.frequencyEver] = Double(usage.frequency)
                if let last = usage.executed.last {
                    candidate.values[.lastNavigated] = input.now.timeIntervalSince(last)
                }
            }
            return candidate
        }
    }

    private static func matches(in input: RankingInput) -> [RankingCandidate] {
        let listed = input.matches.enumerated().map { (RankedRow.match($0), $1) }
        let additional = input.additionalMatches.enumerated().compactMap { index, match -> (RankedRow, RankingMatch)? in
            switch match.kind {
            case .searchWhatYouTyped, .historyURL, .historyTitle, .urlWhatYouTyped, .navSuggest:
                (.additionalMatch(index), match)
            case .searchHistory, .searchSuggest, .searchSuggestEntity, .searchOtherEngine: nil
            }
        }
        return (listed + additional).map { row, match in
            var candidate = RankingCandidate(row: row, source: .match(match))
            candidate.values[.chromiumRank] = match.chromiumRank.map(Double.init)
            candidate.values[.chromiumRelevanceScore] = Double(match.relevance)
            candidate.values[.frequencyEver] = match.visitCount.map(Double.init)
            candidate.values[.typedCountEver] = match.typedCount.map(Double.init)
            candidate.values[.lastNavigated] = match.lastVisited.map { input.now.timeIntervalSince($0) }
            return candidate
        }
    }

    private static func measure(_ candidate: inout RankingCandidate, query: String) {
        if case .command(let command) = candidate.source {
            var best = (score: 0.0, position: Double.infinity, percentage: 0.0)
            for property in command.searchableProperties {
                guard let found = TextMatch.first(query, in: property) else { continue }
                best.score = max(best.score, found.score)
                best.position = min(best.position, found.position)
                best.percentage = max(best.percentage, Double(query.count) / Double(property.count))
            }
            guard best.score > 0 else { return }
            candidate.values[.hotWordsScore] = best.score
            candidate.values[.hotWordsPosition] = best.position
            candidate.values[.hotWordsPercentage] = best.percentage
            return
        }
        guard !query.isEmpty else { return }
        let title = String(candidate.title.lowercased().prefix(512))
        let url = candidate.isNavigation ? String(ReadableAddress.key(candidate.url).prefix(512)) : ""
        if let found = TextMatch.first(query, in: url) {
            candidate.values[.urlMatchScore] = found.score
            candidate.values[.urlMatchPosition] = found.position
            candidate.values[.urlMatchPercentage] = Double(query.count) / Double(url.count)
        }
        if let found = TextMatch.first(query, in: title) {
            candidate.values[.titleMatchScore] = found.score
            candidate.values[.titleMatchPosition] = found.position
            candidate.values[.titleMatchPercentage] = Double(query.count) / Double(title.count)
        }
    }
}
