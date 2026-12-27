import Foundation
import OdyDomain
import OdyIdentity

struct LegacyRecordComparison {
    let state: LegacySidebar
    let records: [ContextRecords]
    let tabs: [TabID: Tab]
    let archive: Set<ArchiveEntryID>

    init(state: LegacySidebar, records: [ContextRecords]) {
        self.state = state
        self.records = records
        tabs = Dictionary(
            records.flatMap { $0.tabs.map { ($0.key, $0.value) } }, uniquingKeysWith: { first, _ in first })
        archive = Set(records.flatMap { $0.archive.ids })
    }

    func differences(of legacy: LegacyTab, in item: LegacyItem) -> [String]? {
        let parent = item.parentID.flatMap { state.tree[$0] }
        let panes = parent.map { $0.childIDs.filter { state.tree.tab($0) != nil } } ?? []
        let isPane = parent.map { if case .splitView = $0.kind { panes.count > 1 } else { false } } ?? false
        let owner = isPane ? parent.map { TabID($0.id) } : TabID(legacy.id)
        guard let tab = owner.flatMap({ tabs[$0] }), let content = tab.contents[id: ContentID(legacy.id)] else {
            return nil
        }
        let mute: MuteSetting? = legacy.muteStatus.map { $0 == .mute ? .muted : .audible }
        var checks: [(String, Bool)] = [
            ("address", content.address == legacy.url), ("title", content.title == legacy.title),
            ("mute", content.mute == mute), ("opener", content.opener?.rawValue == legacy.openerID),
            ("shownBeforeCreation", content.shownBeforeCreation?.rawValue == legacy.activeTabBeforeCreationID),
        ]
        if isPane {
            checks.append(("paneIndex", tab.contents.index(id: content.id) == panes.firstIndex(of: legacy.id)))
        } else {
            let managed = parent?.folder?.gitHub != nil
            checks += [
                ("single", !tab.isSplit && tab.layout == nil), ("customTitle", tab.customTitle == legacy.customTitle),
                ("icon", tab.icon == legacy.icon), ("viewedAt", tab.viewedAt == legacy.viewedAt),
                ("liveLink", tab.liveLink == (managed ? legacy.liveURL : nil)),
            ]
        }
        return checks.filter { !$0.1 }.map { "\(legacy.id) \($0.0)" }
    }

    func differences(of legacy: LegacySplit, in item: LegacyItem) -> [String]? {
        let panes = item.childIDs.filter { state.tree.tab($0) != nil }
        guard panes.count > 1, let tab = tabs[TabID(item.id)] else { return nil }
        let shares = zip(tab.shares, legacy.shares(of: panes).map(Double.init))
        let checks: [(String, Bool)] = [
            ("order", tab.contents.ids.map(\.rawValue) == panes),
            ("orientation", tab.layout?.orientation.rawValue == legacy.layoutOrientation.rawValue),
            ("proportions", tab.shares.count == panes.count && shares.allSatisfy { abs($0 - $1) < 1e-9 }),
            ("customTitle", tab.customTitle == legacy.title), ("icon", tab.icon == legacy.icon),
        ]
        return checks.filter { !$0.1 }.map { "\(item.id) \($0.0)" }
    }

    func differences(of legacy: LegacyFolder, in item: LegacyItem) -> [String]? {
        let id = FolderID(item.id)
        guard let holder = records.first(where: { $0.folders[id] != nil }), let folder = holder.folders[id] else {
            return nil
        }
        let checks: [(String, Bool)] = [
            ("title", folder.title == legacy.title), ("icon", folder.icon == legacy.icon),
            ("management", folder.isManaged == (legacy.gitHub != nil)),
            ("order", Array(holder.items(in: .folder(id))) == expected(under: item, folders: true)),
        ]
        return checks.filter { !$0.1 }.map { "\(item.id) \($0.0)" }
    }

    func orderDifferences(under root: LegacyItem) -> [String] {
        let all = records.flatMap { record in record.membership.map { (record, $0.key, Array($0.value)) } }
        if let space = state.allSpaces.first(where: { $0.pinnedRootID == root.id }) {
            let held = all.first { $0.1 == .container(.pinned(SpaceID(space.id))) }?.2
            return held == expected(under: root, folders: true) ? [] : ["\(root.id) pinned order"]
        }
        if let profile = state.profiles.first(where: { $0.favoritesRootID == root.id }) {
            guard let first = state.spaces.first(where: { $0.profileID == profile.id }) else { return [] }
            let held = all.first { $0.1 == .container(.favorites(SpaceID(first.id))) }?.2
            return held == expected(under: root, folders: false) ? [] : ["\(root.id) favorites order"]
        }
        guard let space = state.allSpaces.first(where: { $0.unpinnedRootID == root.id }) else { return [] }
        let expected = expected(under: root, folders: false)
        let lists = all.filter { $0.1.container?.space == SpaceID(space.id) && $0.1.container?.window != nil }.map(\.2)
        let placed = lists.map { list in list.filter(expected.contains) }
        let ordered = placed.allSatisfy { list in list == expected.filter(list.contains) }
        return ordered && placed.map(\.count).reduce(0, +) == expected.count ? [] : ["\(root.id) ordinary order"]
    }

    private func expected(under item: LegacyItem, folders: Bool) -> [ItemID] {
        item.childIDs.compactMap { state.tree[$0] }.flatMap { child -> [ItemID] in
            switch child.kind {
            case .tab: return [.tab(TabID(child.id))]
            case .folder: return folders ? [.folder(FolderID(child.id))] : expected(under: child, folders: false)
            case .splitView:
                let panes = child.childIDs.filter { state.tree.tab($0) != nil }
                if panes.count > Tab.contentLimit { return [] }
                return panes.count > 1 ? [.tab(TabID(child.id))] : panes.map { .tab(TabID($0)) }
            case .container: return []
            }
        }
    }
}
