import Foundation
import OdyDomain
import OdyIdentity

extension TabSwitching {
    package var ordered: [ContentID] {
        guard let outline = picks.outline(selection.shownSpace), let store = records.store(owning: outline.space)
        else { return [] }
        let favorites = store.items(in: .container(.favorites(outline.space))).compactMap(\.tab)
        let rows = outline.rows.filter { !$0.isFolder }.compactMap(\.item.tab)
        return (favorites + rows).compactMap { tab in
            guard let record = store.tab(tab) else { return nil }
            return focused(record) ?? record.contents.ids.first
        }
    }

    package func selectAdjacent(_ offset: Int) {
        let contents = ordered
        guard let last = contents.indices.last else { return }
        guard let current = selection.current, let index = contents.firstIndex(of: current) else {
            return select(contents[offset > 0 ? 0 : last])
        }
        select(contents[(index + offset + contents.count) % contents.count])
    }

    package func select(at index: Int) {
        let contents = ordered
        if contents.indices.contains(index) { select(contents[index]) }
    }

    package func showFirst() {
        if let first = ordered.first { select(first) } else { openNewTabBar() }
    }
}
