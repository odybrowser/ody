import Foundation

package struct HistoryGroup<Item: Identifiable & Equatable & Sendable>: Identifiable, Equatable, Sendable {
    package let id: String
    package let title: String?
    package var items: [Item]
}

package enum HistorySort: Hashable, CaseIterable, Sendable {
    case date, site, lastVisited

    package var title: String {
        switch self {
        case .date: "By Date"
        case .site: "By Site"
        case .lastVisited: "By Last Visited"
        }
    }

    package func groups<Item>(
        of items: [Item], date: (Item) -> Date?, address: (Item) -> String, now: Date = .now
    ) -> [HistoryGroup<Item>] {
        switch self {
        case .date: byDay(items, date: date, now: now)
        case .site: bySite(items, address: address)
        case .lastVisited: items.isEmpty ? [] : [HistoryGroup(id: "", title: nil, items: items)]
        }
    }

    private func byDay<Item>(_ items: [Item], date: (Item) -> Date?, now: Date) -> [HistoryGroup<Item>] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var groups: [HistoryGroup<Item>] = []
        for item in items {
            let title = date(item).map { Self.dayTitle(of: $0, today: today, calendar: calendar) } ?? "Earlier"
            if let index = groups.firstIndex(where: { $0.title == title }) {
                groups[index].items.append(item)
            } else {
                groups.append(HistoryGroup(id: title, title: title, items: [item]))
            }
        }
        return groups
    }

    private static func dayTitle(of date: Date, today: Date, calendar: Calendar) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: today).day ?? 0
        return days <= 0 ? "Today" : days == 1 ? "Yesterday" : "\(days) days ago"
    }

    private func bySite<Item>(_ items: [Item], address: (Item) -> String) -> [HistoryGroup<Item>] {
        var sites: [String: [Item]] = [:]
        for item in items { sites[Self.site(of: address(item)), default: []].append(item) }
        return sites.keys.sorted { one, other in
            if one.isEmpty || other.isEmpty { return !one.isEmpty }
            return one.localizedCaseInsensitiveCompare(other) == .orderedAscending
        }.map { HistoryGroup(id: $0, title: $0.isEmpty ? "Other" : $0, items: sites[$0] ?? []) }
    }

    private static func site(of address: String) -> String {
        guard let parts = URLComponents(string: address), ["http", "https"].contains(parts.scheme?.lowercased()),
            let host = parts.host?.lowercased(), !host.isEmpty
        else { return "" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
