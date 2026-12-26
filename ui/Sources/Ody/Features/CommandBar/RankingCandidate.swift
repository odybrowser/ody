import Foundation

struct RankingCandidate {
    enum Source {
        case tab(CommandBarTab)
        case command(RankingCommand)
        case match(RankingMatch)
    }

    let row: RankedRow
    let source: Source
    var values: [RankingFeature: Double] = [:]
    var boosts: [RankingBoost] = []
    var score = 0.0

    func value(_ feature: RankingFeature) -> Double { values[feature] ?? feature.weighting.defaultValue }

    var kind: RankingMatchKind? {
        if case .match(let match) = source { match.kind } else { nil }
    }

    var tab: CommandBarTab? {
        if case .tab(let tab) = source { tab } else { nil }
    }

    var isTab: Bool { tab != nil }

    var isCommand: Bool {
        if case .command = source { true } else { false }
    }

    var isHistory: Bool { kind?.isHistory == true }

    var isNavigation: Bool { isTab || isHistory || kind == .urlWhatYouTyped || kind == .navSuggest }

    var url: URL? {
        switch source {
        case .tab(let tab): tab.url
        case .match(let match): match.url
        case .command: nil
        }
    }

    var title: String {
        switch source {
        case .tab(let tab): tab.title
        case .command(let command): command.title
        case .match(let match): match.title
        }
    }

    var key: String {
        if case .command(let command) = source { return RankingKey.command(command.id) }
        return isTab ? RankingKey.tab(url) : isNavigation ? RankingKey.page(url) : RankingKey.search(title)
    }

    var archetype: Double {
        switch source {
        case .command: 104
        case .tab: 101
        case .match(let match):
            switch match.kind {
            case .searchWhatYouTyped, .historyURL, .historyTitle, .urlWhatYouTyped: 100
            case .searchHistory: 99
            case .navSuggest: 96
            case .searchOtherEngine: 96.2
            case .searchSuggest, .searchSuggestEntity: 95
            }
        }
    }
}

package enum RankingKey {
    package static func command(_ id: String) -> String { "command " + id }
    package static func tab(_ url: URL?) -> String { "tab " + ReadableAddress.key(url) }
    package static func page(_ url: URL?) -> String { "url " + ReadableAddress.key(url) }
    package static func search(_ title: String) -> String { "search " + title.lowercased() }
}
