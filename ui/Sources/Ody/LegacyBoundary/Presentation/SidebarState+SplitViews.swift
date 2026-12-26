import Foundation

extension SidebarState {
    func splitViewID(containing tabID: UUID) -> UUID? {
        guard let parentID = tree[tabID]?.parentID, case .splitView = tree[parentID]?.kind else { return nil }
        return parentID
    }

    func splitView(_ id: UUID) -> SidebarSplitViewData? {
        if case .splitView(let data) = tree[id]?.kind { return data }
        return nil
    }

    func presentedTabIDs(with tabID: UUID) -> [UUID] {
        splitViewID(containing: tabID).flatMap { tree[$0]?.childIDs } ?? [tabID]
    }

    func entries(in spaceID: UUID, pinned: Bool) -> [SidebarEntry] {
        guard let rootID = space(spaceID)?.rootID(pinned: pinned) else { return [] }
        return (tree[rootID]?.childIDs ?? []).compactMap { id in
            if let tab = tree.tab(id) { return .tab(tab) }
            if let folder = tree.folder(id) { return .folder(folder) }
            if splitView(id) != nil { return .splitView(id: id, tabs: tree.tabs(under: id)) }
            return nil
        }
    }

    private func splitViewSpace(of tabID: UUID, shown spaceID: UUID) -> UUID? {
        guard tree.tab(tabID)?.liveURL == nil else { return nil }
        return isFavorite(tabID) ? (isSelectable(tabID, in: spaceID) ? spaceID : nil) : space(containing: tabID)?.id
    }

    func canAddSplitViewPane(beside anchorID: UUID, in spaceID: UUID) -> Bool {
        splitViewSpace(of: anchorID, shown: spaceID) == spaceID
            && !(isFavorite(anchorID) && splitViewID(containing: anchorID) != nil)
            && presentedTabIDs(with: anchorID).count < SidebarSplitViewData.maxNumberSplit
    }

    func canOpenInSplitView(_ tabID: UUID, beside anchorID: UUID, in spaceID: UUID) -> Bool {
        canAddSplitViewPane(beside: anchorID, in: spaceID) && canJoinSplitView(tabID, of: anchorID, in: spaceID)
    }

    func canJoinSplitView(_ tabID: UUID, of anchorID: UUID, in spaceID: UUID) -> Bool {
        tabID != anchorID && splitViewID(containing: tabID) == nil
            && splitViewSpace(of: tabID, shown: spaceID) == spaceID
            && splitViewSpace(of: anchorID, shown: spaceID) == spaceID
    }

    func canMoveIntoSplitView(_ tabID: UUID, of anchorID: UUID, in spaceID: UUID) -> Bool {
        guard !isFavorite(tabID), let own = space(containing: tabID)?.id, own != spaceID else {
            return canJoinSplitView(tabID, of: anchorID, in: spaceID)
        }
        return splitViewID(containing: tabID) == nil && splitViewSpace(of: tabID, shown: own) == own
            && splitViewSpace(of: anchorID, shown: spaceID) == spaceID
    }

    mutating func takeIntoSplitView(_ tabID: UUID, in spaceID: UUID) -> UUID? {
        guard tree.tab(tabID)?.liveURL == nil, keepsAddress(tabID), splitViewID(containing: tabID) == nil,
            let tab = tree.tab(tabID),
            let place = tree.location(of: tabID), let space = space(containing: tabID) ?? space(spaceID)
        else { return nil }
        let copy = SidebarTab(id: UUID(), title: tab.title, url: tab.url, viewedAt: .now)
        tree.insert(SidebarItem(id: copy.id, kind: .tab(copy)), into: place.parentID, at: place.index)
        tree.move(tabID, into: space.unpinnedRootID, at: 0)
        return copy.id
    }

    mutating func openInSplitView(
        _ tabID: UUID, beside anchorID: UUID, in spaceID: UUID, at index: Int? = nil,
        orientation: SidebarSplitViewData.LayoutOrientation = .horizontal
    ) {
        guard canOpenInSplitView(tabID, beside: anchorID, in: spaceID) else { return }
        if let splitID = splitViewID(containing: anchorID) {
            tree.move(tabID, into: splitID, at: index)
            updateSplitView(splitID) { $0.itemWidthFactors = [:] }
        } else if let place = tree.location(of: anchorID) {
            let splitID = UUID()
            var data = SidebarSplitViewData()
            data.layoutOrientation = orientation
            tree.insert(SidebarItem(id: splitID, kind: .splitView(data)), into: place.parentID, at: place.index)
            tree.move(anchorID, into: splitID)
            tree.move(tabID, into: splitID, at: index)
        }
    }

    mutating func replaceSplitViewPane(_ targetID: UUID, with tabID: UUID, in spaceID: UUID) {
        guard canJoinSplitView(tabID, of: targetID, in: spaceID), let splitID = splitViewID(containing: targetID),
            let pane = tree.location(of: targetID), let place = tree.location(of: splitID)
        else { return }
        tree.move(tabID, into: splitID, at: pane.index)
        tree.move(targetID, into: place.parentID, at: place.index + 1)
        updateSplitView(splitID) { $0.itemWidthFactors[tabID] = $0.itemWidthFactors.removeValue(forKey: targetID) }
    }

    mutating func removeFromSplitView(_ tabIDs: [UUID]) {
        for tabID in tabIDs {
            guard let splitID = splitViewID(containing: tabID), let place = tree.location(of: splitID) else {
                continue
            }
            tree.move(tabID, into: place.parentID, at: place.index + 1)
            updateSplitView(splitID) { $0.itemWidthFactors[tabID] = nil }
        }
    }

    mutating func separateAllSplitViewChildren(_ splitID: UUID) {
        removeFromSplitView((tree[splitID]?.childIDs ?? []).reversed())
    }

    mutating func moveSplitViewPane(_ tabID: UUID, by offset: Int) {
        guard let splitID = splitViewID(containing: tabID), let place = tree.location(of: tabID) else { return }
        tree.move(tabID, into: splitID, at: place.index + offset + (offset > 0 ? 1 : 0))
    }

    mutating func restoreSplitView(_ closed: ClosedSplitView, tabs: [SidebarTab], at index: Int) {
        guard tree[closed.id] == nil, tree[closed.parentID] != nil else { return }
        tree.insert(SidebarItem(id: closed.id, kind: .splitView(closed.data)), into: closed.parentID, at: index)
        for tab in tabs where tree[tab.id] == nil {
            archive.removeAll { $0.id == tab.id }
            tree.append(SidebarItem(id: tab.id, kind: .tab(tab)), to: closed.id)
        }
    }

    mutating func duplicateSplitView(_ id: UUID) -> [UUID] {
        guard var data = splitView(id), let place = tree.location(of: id) else { return [] }
        let tabs = tree.tabs(under: id)
        let copies = tabs.map { SidebarTab(id: UUID(), title: $0.title, url: $0.url, viewedAt: .now) }
        data.itemWidthFactors = Dictionary(
            uniqueKeysWithValues: zip(tabs, copies).compactMap { tab, copy in
                data.itemWidthFactors[tab.id].map { (copy.id, $0) }
            })
        let copyID = UUID()
        tree.insert(SidebarItem(id: copyID, kind: .splitView(data)), into: place.parentID, at: place.index + 1)
        for copy in copies { tree.append(SidebarItem(id: copy.id, kind: .tab(copy)), to: copyID) }
        return copies.map(\.id)
    }

    mutating func move(_ ids: [UUID], toSpace spaceID: UUID) {
        guard let space = space(spaceID) else { return }
        let pinned = ids.filter { id in
            tree.folder(id) != nil || (splitView(id) != nil ? tree[id]?.childIDs.first : id).map(isPinned) == true
        }
        for id in pinned { tree.move(id, into: space.pinnedRootID ?? space.unpinnedRootID) }
        for id in ids.reversed() where !pinned.contains(id) { tree.move(id, into: space.unpinnedRootID, at: 0) }
    }

    mutating func resetSplitViewNameAndIcon(_ id: UUID) {
        updateSplitView(id) {
            $0.title = nil
            $0.icon = nil
        }
    }

    mutating func renameSplitView(_ id: UUID, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        updateSplitView(id) { $0.title = title.isEmpty ? nil : title }
    }

    mutating func updateSplitView(_ id: UUID, _ modify: (inout SidebarSplitViewData) -> Void) {
        tree.update(id) { item in
            guard case .splitView(var data) = item.kind else { return }
            modify(&data)
            item.kind = .splitView(data)
        }
    }

    mutating func remakeSplitView(_ closed: ClosedSplitView) {
        guard tree[closed.id] == nil, tree[closed.parentID] != nil else { return }
        let rest = closed.tabIDs.filter { tree[$0]?.parentID == closed.parentID }
        let index = rest.first.flatMap { tree.location(of: $0)?.index } ?? closed.index
        tree.insert(SidebarItem(id: closed.id, kind: .splitView(closed.data)), into: closed.parentID, at: index)
        for tabID in rest { tree.move(tabID, into: closed.id) }
    }

    mutating func dissolveSplitViews() {
        for (id, item) in tree.items {
            guard case .splitView = item.kind, item.childIDs.count < 2, let place = tree.location(of: id) else {
                continue
            }
            if let tabID = item.childIDs.first { tree.move(tabID, into: place.parentID, at: place.index) }
            tree.remove(id)
        }
    }
}
