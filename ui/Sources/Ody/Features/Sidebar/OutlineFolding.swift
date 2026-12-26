import OdyDomain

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

    package init(_ outline: WindowOutline, folding: OutlineFolding, contents: (TabID) -> [ContentID]) {
        func row(_ tab: TabID, depth: Int) -> Row {
            let shown = contents(tab)
            return Row(item: .tab(tab), kind: shown.count == 1 ? .tab(shown[0]) : .split(shown), depth: depth)
        }
        let pinned: [Row]
        if folding.isPinnedCollapsed {
            pinned = outline.pinned.compactMap { $0.item.tab }.filter(folding.kept.contains).map { row($0, depth: 0) }
        } else {
            pinned = Self.folded(outline.pinned, folding: folding, row: row)
        }
        self.init(
            space: outline.space, pinned: pinned, ordinary: outline.ordinary.map { row($0, depth: 0) },
            isPinnedCollapsed: folding.isPinnedCollapsed)
    }

    private static func folded(
        _ rows: [WindowOutline.Row], folding: OutlineFolding, row: (TabID, Int) -> Row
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
                shown.append(row(tab, entry.depth))
            case .folder(let folder):
                let holds = holders.contains(folder)
                if within == .kept, !holds { continue }
                let isExpanded = within == .all && folding.expanded.contains(folder)
                let isPeeked = !isExpanded && holds
                shown.append(
                    Row(
                        item: .folder(folder), kind: .folder(isExpanded: isExpanded, isPeeked: isPeeked),
                        depth: entry.depth))
                if isExpanded { reach.append(.all) } else if isPeeked { reach.append(.kept) }
            }
        }
        return shown
    }
}
