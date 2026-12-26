import AppKit
import ODK
import OdyApplication

struct CommandBarProfileState: Equatable {
    var mostVisitedSites: [MostVisitedSite] = []
    var siteEngagementScores: [String: Double] = [:]
    var favicons: [URL: NSImage] = [:]
}

@MainActor
enum CommandBarRows {
    static func ranked(
        query: String, matches: [AutocompleteMatch], additionalMatches: [AutocompleteMatch], tabs: [CommandBarTab],
        commands: [CommandAction], commandUsage: [String: CommandUsage], profile: CommandBarProfileState,
        lastPick: CommandBarPick?, now: Date
    ) -> [CommandBar.Row] {
        var input = RankingInput(query: query, now: now)
        input.matches = matches.map(\.ranking)
        input.additionalMatches = additionalMatches.map(\.ranking)
        input.tabs = tabs
        input.commands = commands.map(\.ranking)
        input.commandUsage = commandUsage
        input.mostVisited = profile.mostVisitedSites.map(\.url)
        input.siteEngagement = profile.siteEngagementScores
        input.lastPick = lastPick
        return CommandBarRanker.rank(input).map { row in
            switch row {
            case .tab(let index): CommandBar.Row(source: .tab(tabs[index]))
            case .command(let index): CommandBar.Row(source: .command(commands[index]))
            case .match(let index): CommandBar.Row(source: .match(matches[index]))
            case .additionalMatch(let index): CommandBar.Row(source: .match(additionalMatches[index]))
            }
        }
    }

    static func empty(
        current: CommandBarPage?, tabs: [CommandBarTab], sites: [MostVisitedSite], switchesToTabs: Bool
    ) -> [CommandBar.Row] {
        EmptyBarOrder.rows(current: current?.url, tabs: tabs, mostVisited: sites.map(\.url)).compactMap { row in
            switch row {
            case .current: return current.map { CommandBar.Row(source: .page($0)) }
            case .tab(let index):
                let tab = tabs[index]
                let page = CommandBarPage(url: tab.url, title: tab.title, content: tab.content)
                return CommandBar.Row(source: switchesToTabs ? .tab(tab) : .page(page))
            case .site(let index):
                let site = sites[index]
                let title = site.title.isEmpty ? site.url.host() ?? ReadableAddress.text(site.url) : site.title
                return CommandBar.Row(source: .page(CommandBarPage(url: site.url, title: title)))
            }
        }
    }
}

extension AutocompleteMatch {
    var rankingTitle: String {
        kind == .historyURL || kind == .historyTitle || kind == .navSuggest
            ? (description.isEmpty ? contents : description) : contents
    }

    fileprivate var ranking: RankingMatch {
        RankingMatch(
            kind: kind.ranking, title: rankingTitle, url: url, chromiumRank: chromiumRank, relevance: Int(relevance),
            visitCount: visitCount.map { Int($0) }, typedCount: typedCount.map { Int($0) }, lastVisited: lastVisited)
    }
}

extension AutocompleteMatch.Kind {
    fileprivate var ranking: RankingMatchKind {
        switch self {
        case .searchWhatYouTyped: .searchWhatYouTyped
        case .historyURL: .historyURL
        case .historyTitle: .historyTitle
        case .urlWhatYouTyped: .urlWhatYouTyped
        case .searchHistory: .searchHistory
        case .navSuggest: .navSuggest
        case .searchOtherEngine: .searchOtherEngine
        case .searchSuggest: .searchSuggest
        case .searchSuggestEntity: .searchSuggestEntity
        }
    }
}

extension CommandAction {
    fileprivate var ranking: RankingCommand {
        RankingCommand(id: id, title: title, bump: bump, searchableProperties: searchableProperties)
    }
}
