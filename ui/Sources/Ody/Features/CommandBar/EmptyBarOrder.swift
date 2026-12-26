import Foundation

package enum EmptyBarRow: Hashable, Sendable {
    case current
    case tab(Int)
    case site(Int)
}

package enum EmptyBarOrder {
    package static let maxSuggestions = 4

    package static func rows(current: URL?, tabs: [CommandBarTab], mostVisited: [URL]) -> [EmptyBarRow] {
        var rows: [EmptyBarRow] = []
        var addresses: Set<String> = []
        var remaining = Array(tabs.enumerated())
        func add(_ row: EmptyBarRow, at url: URL) {
            guard rows.count < maxSuggestions, addresses.insert(ReadableAddress.key(url)).inserted else { return }
            rows.append(row)
        }
        func add(_ tab: (offset: Int, element: CommandBarTab)) {
            remaining.removeAll { $0.element.content == tab.element.content }
            add(.tab(tab.offset), at: tab.element.url)
        }
        if let current { add(.current, at: current) }
        let active = remaining.filter { $0.element.activeAt != nil }
        for tab in active.sorted(by: { $0.element.activeAt! > $1.element.activeAt! }) { add(tab) }
        for site in mostVisited {
            if let tab = remaining.first(where: { $0.element.url.absoluteString == site.absoluteString }) { add(tab) }
        }
        for tab in remaining.sorted(by: { $0.element.viewedAt ?? .distantPast > $1.element.viewedAt ?? .distantPast }) {
            add(tab)
        }
        for (index, site) in mostVisited.enumerated()
        where !site.absoluteString.contains("chrome.google.com/webstore") {
            add(.site(index), at: site)
        }
        return rows
    }
}
