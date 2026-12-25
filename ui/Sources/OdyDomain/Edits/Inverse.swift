extension ContextRecords {
    package func inverse(of edit: TabEdit) -> [TabEdit]? {
        switch edit {
        case .insertTab(let tab, _, _): [.removeItems([.tab(tab.id)])]
        case .insertFolder(let folder, _, _): [.removeItems([.folder(folder.id)])]
        case .moveItems(let items, _, _): inverseMove(items)
        case .restoreItems(let places): inverseMove(places.map(\.item))
        case .renameSpace(let id, _): spaces[id].map { [.renameSpace(id, to: $0.name)] }
        case .setSpaceIcon(let id, _): spaces[id].map { [.setSpaceIcon(id, to: $0.icon)] }
        case .renameTab(let id, _): tabs[id].map { [.renameTab(id, to: $0.customTitle ?? "")] }
        case .setTabIcon(let id, _): tabs[id].map { [.setTabIcon(id, to: $0.icon)] }
        case .setFolderIcon(let id, _): folders[id].map { [.setFolderIcon(id, to: $0.icon)] }
        case .setLayout(let id, _): tabs[id]?.layout.map { [.setLayout(id, $0)] }
        case .archive(let ids, _, _): inverseArchive(ids)
        case .archiveContent(let id, _, _):
            closedContent(id, detachedAs: .fresh()).map { [.reopenContent($0, fallback: $0.root)] }
        default: nil
        }
    }

    private func inverseMove(_ items: [ItemID]) -> [TabEdit]? {
        var places: [ItemPlace] = []
        for item in topLevel(items) {
            guard let place = try? requirePlace(of: item), item.tab.flatMap({ tabs[$0]?.liveLink }) == nil else {
                return nil
            }
            places.append(ItemPlace(item: item, parent: place.parent, index: place.index))
        }
        return [.restoreItems(places)]
    }

    private func inverseArchive(_ ids: [TabID]) -> [TabEdit]? {
        var edits: [TabEdit] = []
        for id in ids {
            guard let closed = closedTab(id) else { return nil }
            edits.append(.reopen(closed, fallback: closed.root))
        }
        return edits.sorted { lhs, rhs in
            guard case .reopen(let first, _) = lhs, case .reopen(let second, _) = rhs else { return false }
            return first.index < second.index
        }
    }
}
