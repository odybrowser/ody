import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacyCommandBarSource: CommandBarSource {
    weak var model: WindowModel?
    private let store: SidebarStore

    init(store: SidebarStore) {
        self.store = store
    }

    var currentPage: CommandBarPage? {
        guard let model, let url = model.address else { return nil }
        let tab = model.peek == nil ? model.selectedTab : nil
        let title = tab?.customTitle ?? model.frontPage?.title ?? tab?.title ?? ""
        return CommandBarPage(
            url: url, title: title.isEmpty ? url.host() ?? ReadableAddress.text(url) : title,
            content: tab.map { ContentID($0.id) }, isCurrent: true)
    }

    var tabs: [CommandBarTab] {
        guard let model, let space = model.space, !model.isLittle else { return [] }
        let state = model.state
        let others = model.spaces.filter { $0.profileID == space.profileID && $0.id != space.id }
        let listed: [(SidebarTab, String?)] =
            state.selectableTabs(in: space.id).map { ($0, nil) }
            + others.flatMap { other in state.tabs(in: other.id).map { ($0, other.name) } }
        let presented = model.presentedTabIDs
        return listed.compactMap { tab, spaceName in
            let split = state.splitViewID(containing: tab.id)
            if let split, model.focusedTabID(of: split) != tab.id { return nil }
            guard !presented.contains(tab.id), let url = model.liveURL(of: tab.id) else { return nil }
            return CommandBarTab(
                content: ContentID(tab.id), savedTitle: tab.title, customTitle: tab.customTitle, url: url,
                spaceName: spaceName, activeAt: model.lastActiveDates[tab.id] ?? model.createdDates[tab.id],
                viewedAt: tab.viewedAt, isVisible: store.windows.contains { $0.presentedTabIDs.contains(tab.id) },
                saveLevel: state.keepsAddress(tab.id) ? folderDepth(of: tab.id, in: state) : nil, isSplit: split != nil)
        }
    }

    private func folderDepth(of id: UUID, in state: SidebarState) -> Int {
        var depth = 0
        var parentID = state.tree[id]?.parentID
        while let id = parentID, let parent = state.tree[id], parent.parentID != nil {
            depth += 1
            parentID = parent.parentID
        }
        return depth
    }
}
