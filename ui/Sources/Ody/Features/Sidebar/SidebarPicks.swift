import Observation
import OdyDomain
import OdyIdentity

@MainActor
@Observable
package final class SidebarPicks {
    private var picked: [ItemID] = []
    private var range: [ItemID] = []
    private var anchor: ItemID?
    @ObservationIgnored package var outline: (SpaceID) -> SidebarOutline? = { _ in nil }
    @ObservationIgnored package var select: (ContentID) -> Void = { _ in }
    @ObservationIgnored private let records: WindowRecords
    @ObservationIgnored private let selection: WindowSelection

    package init(records: WindowRecords, selection: WindowSelection) {
        self.records = records
        self.selection = selection
    }

    package var items: [ItemID] {
        guard !picked.isEmpty || !range.isEmpty, let outline = outline(selection.shownSpace) else { return [] }
        let current = selection.current.flatMap(records.item(of:))
        let chosen = (outline.pinned + outline.ordinary).map(\.item).filter {
            isPlain($0) && ($0 == current || picked.contains($0) || range.contains($0))
        }
        return chosen.count > 1 ? chosen : []
    }

    package var tabs: [TabID] {
        let tabs = items.compactMap(\.tab)
        return tabs.count > 1 ? tabs : []
    }

    package func clear() {
        guard !picked.isEmpty || !range.isEmpty || anchor != nil else { return }
        picked = []
        range = []
        anchor = nil
    }

    package func toggle(_ item: ItemID) {
        guard isPickable(item) else { return }
        guard item == selection.current.flatMap(records.item(of:)) else {
            if picked.contains(item) || range.contains(item) {
                remove(item)
            } else {
                picked.append(item)
                anchor = item
            }
            return
        }
        guard let next = tabs.first(where: { .tab($0) != item }),
            let content = records.tab(next)?.contents.ids.first
        else { return }
        remove(item)
        remove(.tab(next))
        select(content)
    }

    package func extend(to item: ItemID) {
        let start = anchor.flatMap { isPickable($0) ? $0 : nil } ?? selection.current.flatMap(records.item(of:))
        guard let start, isPickable(start), isPickable(item), let outline = outline(selection.shownSpace) else {
            return
        }
        let pinned = outline.pinned.map(\.item)
        guard pinned.contains(start) == pinned.contains(item) else { return }
        let rows = (pinned.contains(start) ? pinned : outline.ordinary.map(\.item)).filter(isPickable)
        guard let from = rows.firstIndex(of: start), let to = rows.firstIndex(of: item) else { return }
        range = Array(rows[min(from, to)...max(from, to)])
    }

    private func remove(_ item: ItemID) {
        picked.removeAll { $0 == item }
        range.removeAll { $0 == item }
        if anchor == item { anchor = nil }
    }

    private func isPlain(_ item: ItemID) -> Bool {
        item.tab.map { records.tab($0)?.isSplit == false } ?? true
    }

    private func isPickable(_ item: ItemID) -> Bool {
        guard let root = records.root(of: item), root.space == selection.shownSpace else { return false }
        if case .favorites = root { return false }
        return records.space(of: item) != nil && isPlain(item)
    }
}
