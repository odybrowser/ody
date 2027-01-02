import Foundation

package struct ArchiveFilter: Equatable, Sendable {
    package enum Source: Hashable, Sendable { case littleWindow, space(UUID) }

    package var search = ""
    package var reasons: Set<ArchiveEntry.Reason> = []
    package var sources: Set<Source> = []
    package var period: HistoryPeriod?
    package var sort = HistorySort.date

    package init() {}

    package func isNarrowed(showing source: HistorySource) -> Bool {
        period != nil || sort != .date || (source == .closedTabs && (!reasons.isEmpty || !sources.isEmpty))
    }

    package mutating func toggle(_ wanted: HistoryPeriod) {
        period = period == wanted ? nil : wanted
    }

    package mutating func toggle(_ reason: ArchiveEntry.Reason) {
        if reasons.remove(reason) == nil { reasons.insert(reason) }
    }

    package mutating func toggle(_ source: Source) {
        if sources.remove(source) == nil { sources.insert(source) }
    }

    package func matches(_ entry: ArchiveEntry) -> Bool {
        (reasons.isEmpty || reasons.contains(entry.reason)) && matches(entry.source)
            && (search.isEmpty || entry.title.localizedCaseInsensitiveContains(search)
                || entry.address.localizedCaseInsensitiveContains(search))
    }

    private func matches(_ source: ArchiveEntry.Source?) -> Bool {
        guard !sources.isEmpty else { return true }
        switch source {
        case .littleWindow: return sources.contains(.littleWindow)
        case .space(let id): return sources.contains(.space(id))
        case .standaloneSidebar, nil: return false
        }
    }

    package func groups(of entries: [ArchiveEntry], now: Date = .now) -> [HistoryGroup<ArchiveEntry>] {
        let start = period?.start(before: now)
        let shown = entries.reversed().filter { entry in
            matches(entry) && (start.map { entry.archivedAt >= $0 } ?? true)
        }
        return sort.groups(of: shown, date: \.archivedAt, address: \.address, now: now)
    }
}
