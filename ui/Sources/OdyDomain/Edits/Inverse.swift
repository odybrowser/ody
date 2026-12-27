import OdyIdentity

extension ContextRecords {
    package func inverse(of edit: TabEdit, applied after: ContextRecords) -> [TabEdit]? {
        switch edit {
        case .expect: []
        case .insertTab(let tab, _, _):
            removal(of: .tab(tab.id), still: .contents(tab.id, tab.contents.ids.elements), applied: after)
        case .insertFolder(let folder, _, _):
            removal(of: .folder(folder.id), still: .members(.folder(folder.id), []), applied: after)
        case .moveItems(let items, _, _): inverseMove(items, applied: after)
        case .restoreItems(let places): inverseMove(places.map(\.item), applied: after)
        case .moveContent(let id, _): inverseOrder(of: id, applied: after)
        case .renameSpace(let id, _):
            guarded(after.spaces[id].map { .spaceName(id, $0.name) }, spaces[id].map { .renameSpace(id, to: $0.name) })
        case .setSpaceIcon(let id, _):
            guarded(after.spaces[id].map { .spaceIcon(id, $0.icon) }, spaces[id].map { .setSpaceIcon(id, to: $0.icon) })
        case .setSpaceTheme(let id, _):
            guarded(
                after.spaces[id].map { .spaceTheme(id, $0.theme) }, spaces[id].map { .setSpaceTheme(id, to: $0.theme) })
        case .renameTab(let id, _):
            guarded(
                after.tabs[id].map { .tabTitle(id, $0.customTitle) },
                tabs[id].map { .renameTab(id, to: $0.customTitle ?? "") })
        case .setTabIcon(let id, _):
            guarded(after.tabs[id].map { .tabIcon(id, $0.icon) }, tabs[id].map { .setTabIcon(id, to: $0.icon) })
        case .renameFolder(let id, _), .unnameFolder(let id):
            guarded(
                after.folders[id].map { .folderTitle(id, $0.title) },
                folders[id].map { $0.title.isEmpty ? .unnameFolder(id) : .renameFolder(id, to: $0.title) })
        case .setFolderIcon(let id, _):
            guarded(
                after.folders[id].map { .folderIcon(id, $0.icon) }, folders[id].map { .setFolderIcon(id, to: $0.icon) })
        case .setLayout(let id, _):
            guarded(after.tabs[id].map { .layout(id, $0.layout) }, tabs[id]?.layout.map { .setLayout(id, $0) })
        case .archive(let ids, _, _): inverseArchive(ids)
        case .archiveContent(let id, _, _):
            closedContent(id, detachedAs: .fresh()).map { [.reopenContent($0, fallback: $0.root)] }
        default: nil
        }
    }

    private func guarded(_ expectation: Expectation?, _ edit: TabEdit?) -> [TabEdit]? {
        guard let expectation, let edit else { return nil }
        return [.expect([expectation]), edit]
    }

    private func removal(of item: ItemID, still state: Expectation, applied after: ContextRecords) -> [TabEdit]? {
        guard let parent = after.parentByItem[item] else { return nil }
        return [.expect([state, .parent(item, parent)]), .removeItems([item])]
    }

    private func inverseMove(_ items: [ItemID], applied after: ContextRecords) -> [TabEdit]? {
        var places: [ItemPlace] = []
        var expectations: [Expectation] = []
        for item in topLevel(items) {
            guard let place = try? requirePlace(of: item), let moved = after.parentByItem[item] else { return nil }
            let link = item.tab.flatMap { tabs[$0]?.liveLink }
            places.append(ItemPlace(item: item, parent: place.parent, index: place.index, link: link))
            expectations.append(.place(item, in: moved, among: Array(after.items(in: moved))))
        }
        return [.expect(expectations), .restoreItems(places)]
    }

    private func inverseOrder(of content: ContentID, applied after: ContextRecords) -> [TabEdit]? {
        guard let tab = owner(of: content), let index = tab.contents.index(id: content),
            let moved = after.tabs[tab.id]
        else { return nil }
        return [.expect([.contents(tab.id, moved.contents.ids.elements)]), .moveContent(content, to: index)]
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
