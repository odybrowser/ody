import Foundation
import IdentifiedCollections
import OdyDomain

struct LegacyTabConverter {
    let state: SidebarState
    var createdDates: [UUID: Date] = [:]

    func tab(_ item: SidebarItem, issues: inout [LegacyConversionIssue]) -> Tab? {
        switch item.kind {
        case .tab(let tab):
            return Tab(
                id: TabID(tab.id), contents: [content(tab)], customTitle: tab.customTitle, icon: tab.icon,
                createdAt: createdDates[tab.id], viewedAt: tab.viewedAt, liveLink: tab.liveURL)
        case .splitView(let data):
            return split(item, data, issues: &issues)
        case .container, .folder:
            return nil
        }
    }

    func content(_ tab: SidebarTab) -> Content {
        Content(
            id: ContentID(tab.id), address: tab.url, title: tab.title,
            mute: tab.muteStatus.map { $0 == .mute ? .muted : .audible }, opener: tab.openerID.map(ContentID.init),
            shownBeforeCreation: tab.activeTabBeforeCreationID.map(ContentID.init))
    }

    private func split(
        _ item: SidebarItem, _ data: SidebarSplitViewData, issues: inout [LegacyConversionIssue]
    ) -> Tab? {
        let panes = item.childIDs.compactMap { state.tree.tab($0) }
        guard panes.count <= Tab.contentLimit else {
            issues.append(.oversizedSplit(item.id, panes: panes.count))
            return nil
        }
        guard panes.count > 1 else {
            guard let lone = panes.first.flatMap({ state.tree[$0.id] }) else {
                issues.append(.emptySplit(item.id))
                return nil
            }
            return tab(lone, issues: &issues)
        }
        for pane in panes where pane.customTitle != nil || pane.icon != nil { issues.append(.paneNameDropped(pane.id)) }
        return Tab(
            id: TabID(item.id), contents: IdentifiedArray(uniqueElements: panes.map(content)),
            layout: layout(data, panes: panes.map(\.id), of: item.id, issues: &issues), customTitle: data.title,
            icon: data.icon, createdAt: panes.compactMap { createdDates[$0.id] }.min(),
            viewedAt: panes.compactMap(\.viewedAt).max())
    }

    private func layout(
        _ data: SidebarSplitViewData, panes: [UUID], of id: UUID, issues: inout [LegacyConversionIssue]
    ) -> TabLayout {
        var factors = panes.compactMap { pane in data.itemWidthFactors[pane].map { (pane, Double($0)) } }
        if factors.contains(where: { $0.1 <= 0 }) || factors.map(\.1).reduce(0, +) > 1.0001 {
            factors = Array(zip(panes, data.shares(of: panes).map(Double.init)))
            issues.append(.layoutNormalized(id))
        }
        return TabLayout(
            orientation: data.layoutOrientation == .vertical ? .vertical : .horizontal,
            proportions: Dictionary(uniqueKeysWithValues: factors.map { (ContentID($0.0), $0.1) }))
    }
}
