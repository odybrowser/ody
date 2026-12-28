import Foundation
import OdyIdentity

enum RankingOrder {
    static func dedup(_ candidates: [RankingCandidate]) -> [RankingCandidate] {
        var kept: [String: Int] = [:]
        var result: [RankingCandidate] = []
        for candidate in candidates {
            if let index = kept[candidate.key] {
                if candidate.score > result[index].score { result[index] = candidate }
            } else {
                kept[candidate.key] = result.count
                result.append(candidate)
            }
        }
        return result
    }

    static func applyPostSortRules(
        _ rows: inout [RankingCandidate], query: String, lastPick: CommandBarPick?, now: Date
    ) {
        if rows.count > 1, let tab = rows[0].tab, !rows[1].isTab, !tab.isVisible,
            rows[0].value(.lastNavigated) > 604_800
        {
            rows.swapAt(0, 1)
        }
        mergeTabsWithHistory(&rows)
        if let lastPick, lastPick.promotes(at: now), let index = rows.firstIndex(where: { $0.key == lastPick.key }) {
            rows.insert(rows.remove(at: index), at: 0)
        }
        applyPreferredMaxRanks(&rows, query: query)
        if query.contains(" "), rows.first?.isCommand != true, !rows.contains(where: { $0.kind == .urlWhatYouTyped }),
            let index = rows.firstIndex(where: { $0.kind == .searchWhatYouTyped })
        {
            rows.insert(rows.remove(at: index), at: 0)
        }
    }

    private static func mergeTabsWithHistory(_ rows: inout [RankingCandidate]) {
        func address(_ candidate: RankingCandidate) -> String { ReadableAddress.key(candidate.url) }
        let tabs = Dictionary(grouping: rows.filter(\.isTab), by: address)
        var placed: Set<ContentID> = []
        rows = rows.compactMap { candidate in
            if let id = candidate.tab?.content { return placed.insert(id).inserted ? candidate : nil }
            guard candidate.isHistory,
                let tab = tabs[address(candidate)]?.first(where: { $0.tab.map { placed.contains($0.content) } == false }
                ),
                let id = tab.tab?.content
            else { return candidate }
            placed.insert(id)
            return tab
        }
        var shown: Set<String> = []
        rows = rows.filter { candidate in
            if candidate.isTab { shown.insert(address(candidate)) }
            return !candidate.isHistory || !shown.contains(address(candidate))
        }
    }

    private static func applyPreferredMaxRanks(_ rows: inout [RankingCandidate], query: String) {
        let isOperator = TextMatch.isSearchOperator(query)
        func maxRank(_ candidate: RankingCandidate) -> Int? {
            switch candidate.kind {
            case .searchWhatYouTyped: isOperator ? 0 : 1
            case .urlWhatYouTyped: !isOperator && query.count >= 4 ? 0 : nil
            default: nil
            }
        }
        var moved: Set<String> = []
        var index = rows.count - 1
        while index > 0 {
            if let rank = maxRank(rows[index]), rank < index, moved.insert(rows[index].key).inserted {
                rows.insert(rows.remove(at: index), at: rank)
            } else {
                index -= 1
            }
        }
    }
}
