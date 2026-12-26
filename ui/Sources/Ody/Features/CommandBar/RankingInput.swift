import Foundation

package enum RankingMatchKind: Hashable, Sendable {
    case searchWhatYouTyped, historyURL, historyTitle, urlWhatYouTyped, searchHistory, navSuggest
    case searchOtherEngine, searchSuggest, searchSuggestEntity

    package var isHistory: Bool { self == .historyURL || self == .historyTitle }
}

package struct RankingCommand: Equatable, Sendable {
    package var id: String
    package var title: String
    package var bump: Double
    package var searchableProperties: [String]

    package init(id: String, title: String, bump: Double, searchableProperties: [String]) {
        self.id = id
        self.title = title
        self.bump = bump
        self.searchableProperties = searchableProperties
    }

    package func matches(lowercaseQuery: String, queryTokens: [String]) -> Bool {
        let tokens = Set(searchableProperties.flatMap { $0.components(separatedBy: " ") }.filter { !$0.isEmpty })
        if !queryTokens.isEmpty, queryTokens.allSatisfy(tokens.contains) { return true }
        return searchableProperties.contains { $0.contains(lowercaseQuery) }
    }
}

package struct RankingMatch: Equatable, Sendable {
    package var kind: RankingMatchKind
    package var title: String
    package var url: URL?
    package var chromiumRank: Int?
    package var relevance: Int
    package var visitCount: Int?
    package var typedCount: Int?
    package var lastVisited: Date?

    package init(
        kind: RankingMatchKind, title: String, url: URL?, chromiumRank: Int?, relevance: Int, visitCount: Int?,
        typedCount: Int?, lastVisited: Date?
    ) {
        self.kind = kind
        self.title = title
        self.url = url
        self.chromiumRank = chromiumRank
        self.relevance = relevance
        self.visitCount = visitCount
        self.typedCount = typedCount
        self.lastVisited = lastVisited
    }
}

package struct RankingInput: Sendable {
    package var query: String
    package var matches: [RankingMatch] = []
    package var additionalMatches: [RankingMatch] = []
    package var tabs: [CommandBarTab] = []
    package var commands: [RankingCommand] = []
    package var commandUsage: [String: CommandUsage] = [:]
    package var mostVisited: [URL] = []
    package var siteEngagement: [String: Double] = [:]
    package var lastPick: CommandBarPick?
    package var now: Date

    package init(query: String, now: Date) {
        self.query = query
        self.now = now
    }
}

package enum RankedRow: Hashable, Sendable {
    case tab(Int)
    case command(Int)
    case match(Int)
    case additionalMatch(Int)
}
