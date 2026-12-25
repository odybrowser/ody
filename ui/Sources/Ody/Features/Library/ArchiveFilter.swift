import Foundation

package struct ArchiveFilter: Equatable, Sendable {
    package enum Source: Hashable, Sendable { case littleWindow, space(UUID) }

    package var search = ""
    package var reasons: Set<ArchiveEntry.Reason> = []
    package var sources: Set<Source> = []

    package init() {}

    package var isNarrowed: Bool { !reasons.isEmpty || !sources.isEmpty }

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

    package func groups(of entries: [ArchiveEntry], now: Date = .now) -> [ArchiveGroup] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var groups: [ArchiveGroup] = []
        for entry in entries.reversed() where matches(entry) {
            let days =
                calendar.dateComponents([.day], from: calendar.startOfDay(for: entry.archivedAt), to: today).day ?? 0
            let title = days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
            if groups.last?.title == title {
                groups[groups.count - 1].entries.append(entry)
            } else {
                groups.append(ArchiveGroup(title: title, entries: [entry]))
            }
        }
        return groups
    }
}

package struct ArchiveGroup: Identifiable, Equatable, Sendable {
    package let title: String
    package var entries: [ArchiveEntry]

    package var id: String { title }
}
