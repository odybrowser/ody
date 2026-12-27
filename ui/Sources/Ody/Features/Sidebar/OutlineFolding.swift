import OdyDomain
import OdyIdentity

package struct OutlineFolding: Equatable, Sendable {
    package var expanded: Set<FolderID>
    package var kept: Set<TabID>
    package var isPinnedCollapsed: Bool

    package init(expanded: Set<FolderID> = [], kept: Set<TabID> = [], isPinnedCollapsed: Bool = false) {
        self.expanded = expanded
        self.kept = kept
        self.isPinnedCollapsed = isPinnedCollapsed
    }
}

extension SidebarOutline {
    private enum Reach {
        case all
        case kept
    }

    package init(
        _ outline: WindowOutline, folding: OutlineFolding, allowsPinning: Bool = true,
        contents: (TabID) -> [ContentID]
    ) {
        func kind(_ tab: TabID) -> Row.Kind {
            let shown = contents(tab)
            return shown.count == 1 ? .tab(shown[0]) : .split(shown)
        }
        var places: [ItemID: (parent: DropPlacement.List, index: Int, rootIndex: Int)] = [:]
        var counts: [ParentID: Int] = [:]
        var root = 0
        for row in outline.pinned {
            let index = counts[row.parent, default: 0]
            counts[row.parent] = index + 1
            if row.depth == 0 { root = index }
            places[row.item] = (row.parent.folder.map { .folder($0) } ?? .pinned(outline.space), index, root)
        }
        func row(_ item: ItemID, _ kind: Row.Kind, depth: Int) -> Row {
            let place = places[item] ?? (.pinned(outline.space), 0, 0)
            return Row(
                item: item, kind: kind, depth: depth, parent: place.parent, index: place.index,
                rootIndex: place.rootIndex)
        }
        let pinned: [Row]
        if folding.isPinnedCollapsed {
            pinned = outline.pinned.compactMap { $0.item.tab }.filter(folding.kept.contains).map {
                row(.tab($0), kind($0), depth: 0)
            }
        } else {
            pinned = Self.folded(outline.pinned, folding: folding) { item, folder, depth in
                row(
                    item, item.tab.map(kind) ?? .folder(isExpanded: folder.isExpanded, isPeeked: folder.isPeeked),
                    depth: depth)
            }
        }
        self.init(
            space: outline.space, pinned: pinned,
            ordinary: outline.ordinary.enumerated().map { index, tab in
                Row(item: .tab(tab), kind: kind(tab), depth: 0, parent: .ordinary(outline.space), index: index)
            },
            isPinnedCollapsed: folding.isPinnedCollapsed, holdsPinned: !outline.pinned.isEmpty,
            allowsPinning: allowsPinning)
    }

    private static func folded(
        _ rows: [WindowOutline.Row], folding: OutlineFolding,
        row: (ItemID, (isExpanded: Bool, isPeeked: Bool), Int) -> Row
    ) -> [Row] {
        let parents = Dictionary(rows.map { ($0.item, $0.parent) }) { first, _ in first }
        var holders: Set<FolderID> = []
        for tab in folding.kept {
            var parent = parents[.tab(tab)]
            while let folder = parent?.folder, holders.insert(folder).inserted { parent = parents[.folder(folder)] }
        }
        var reach: [Reach] = [.all]
        var shown: [Row] = []
        for entry in rows {
            if reach.count > entry.depth + 1 { reach.removeLast(reach.count - entry.depth - 1) }
            guard reach.count == entry.depth + 1 else { continue }
            let within = reach[entry.depth]
            switch entry.item {
            case .tab(let tab):
                if within == .kept, !folding.kept.contains(tab) { continue }
                shown.append(row(entry.item, (false, false), entry.depth))
            case .folder(let folder):
                let holds = holders.contains(folder)
                if within == .kept, !holds { continue }
                let isExpanded = within == .all && folding.expanded.contains(folder)
                let isPeeked = !isExpanded && holds
                shown.append(row(entry.item, (isExpanded, isPeeked), entry.depth))
                if isExpanded { reach.append(.all) } else if isPeeked { reach.append(.kept) }
            }
        }
        return shown
    }
}
