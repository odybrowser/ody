import OdyIdentity

package struct PaneFocus: Equatable, Sendable {
    private var preferred: [TabID: ContentID] = [:]
    private var orders: [TabID: [ContentID]] = [:]

    package init() {}

    package func preference(in tab: TabID) -> ContentID? { preferred[tab] }

    package mutating func prefer(_ content: ContentID, in tab: TabID) {
        preferred[tab] = content
    }

    package func focus(in tab: TabID, among contents: [ContentID]) -> ContentID? {
        guard let wanted = preferred[tab] else { return contents.last }
        if contents.contains(wanted) { return wanted }
        guard let order = orders[tab], let place = order.firstIndex(of: wanted) else { return contents.last }
        return order[place...].first(where: contents.contains) ?? order[..<place].last(where: contents.contains)
            ?? contents.last
    }

    package mutating func settle(_ tab: TabID, among contents: [ContentID]) {
        if preferred[tab] != nil { preferred[tab] = focus(in: tab, among: contents) }
        orders[tab] = contents
    }

    package mutating func keep(where survives: (TabID) -> Bool) {
        preferred = preferred.filter { survives($0.key) }
        orders = orders.filter { survives($0.key) }
    }
}
