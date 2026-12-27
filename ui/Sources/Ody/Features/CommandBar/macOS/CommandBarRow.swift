import AppKit
import ODK
import OdyApplication
import OdyIdentity

extension CommandBar {
    enum Destination { case newTab, currentTab }

    enum Action {
        case open(URL, background: Bool)
        case openInSplitView(URL)
        case switchTo(ContentID)
        case runCommand(CommandAction)
    }

    struct ScopeColor: Equatable {
        var color: NSColor
        var isFromTable: Bool
    }

    struct FieldText: Equatable {
        var string: String
        var selection: NSRange
    }

    struct Row: Identifiable, Equatable {
        enum Source: Equatable {
            case match(AutocompleteMatch)
            case tab(CommandBarTab)
            case page(CommandBarPage)
            case command(CommandAction)
        }

        let source: Source

        var kind: AutocompleteMatch.Kind? {
            if case .match(let match) = source { match.kind } else { nil }
        }
        var isTab: Bool {
            if case .tab = source { true } else { false }
        }
        var isCommand: Bool {
            if case .command = source { true } else { false }
        }
        var isPage: Bool {
            if case .page = source { true } else { false }
        }
        var isHistory: Bool { kind == .historyURL || kind == .historyTitle }
        var isNavigation: Bool { isTab || isPage || isHistory || kind == .urlWhatYouTyped || kind == .navSuggest }

        var url: URL? {
            switch source {
            case .match(let match): match.url
            case .tab(let tab): tab.url
            case .page(let page): page.url
            case .command: nil
            }
        }

        var title: String {
            switch source {
            case .tab(let tab): tab.title
            case .page(let page): page.title
            case .command(let command): command.title
            case .match(let match): match.rankingTitle
            }
        }

        var id: String {
            if case .command(let command) = source { return RankingKey.command(command.id) }
            return isTab ? RankingKey.tab(url) : isNavigation ? RankingKey.page(url) : RankingKey.search(title)
        }
    }
}
