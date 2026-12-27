import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabDuplication {
    private let records: WindowRecords
    private let selection: WindowSelection
    private let state: WindowState

    package init(records: WindowRecords, selection: WindowSelection, state: WindowState) {
        self.records = records
        self.selection = selection
        self.state = state
    }

    package func copy(_ content: ContentID, at address: URL?, titled title: String?) -> ContentID? {
        guard let store = records.store(holding: content), let tab = records.tab(holding: content),
            let record = tab.contents[id: content]
        else { return nil }
        let id = UUID()
        var copy = Tab(
            id: TabID(id), contents: [Content(id: ContentID(id), address: record.address, title: record.title)],
            customTitle: tab.customTitle, icon: tab.icon, createdAt: .now, viewedAt: .now)
        if let left = records.leftAddress(of: content, at: address) {
            copy.contents[id: ContentID(id)]?.address = left
            copy.contents[id: ContentID(id)]?.title = title ?? ""
            copy.customTitle = nil
        }
        let beside = store.records.parent(of: .tab(tab.id)).flatMap { parent in
            store.items(in: parent).firstIndex(of: .tab(tab.id)).map { (parent, $0 + 1) }
        }
        let top = records.ordinaryList(in: selection.shownSpace).map { (ParentID.container($0), 0) }
        guard let place = records.isFavorite(content) || tab.liveLink != nil ? top : beside,
            (try? store.commit(.insertTab(copy, into: place.0, at: place.1))) != nil
        else { return nil }
        state.created(ContentID(id))
        return ContentID(id)
    }
}
