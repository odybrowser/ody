import Foundation
import OdyDomain
import OdyIdentity

package struct CommandBarPageFacts: Sendable {
    package var address: URL?
    package var activeAt: Date?
    package var isVisible = false
    package var isPresented = false

    package init(address: URL? = nil, activeAt: Date? = nil, isVisible: Bool = false, isPresented: Bool = false) {
        self.address = address
        self.activeAt = activeAt
        self.isVisible = isVisible
        self.isPresented = isPresented
    }
}

@MainActor
package final class StoreCommandBarSource: CommandBarSource {
    private let window: WindowID
    private let stores: ContextStores
    package var membership: () -> WindowMembership = { WindowMembership(shownSpace: nil, selection: [:]) }
    package var focused: (Tab) -> ContentID? = { _ in nil }
    package var facts: (ContentID) -> CommandBarPageFacts = { _ in CommandBarPageFacts() }
    package var page: () -> CommandBarPage? = { nil }

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package var currentPage: CommandBarPage? { page() }

    package var tabs: [CommandBarTab] {
        guard let shown = membership().shownSpace, let store = stores.store(owning: shown) else { return [] }
        let others = stores.directory.references.filter { $0.context == store.context && $0.space != shown }
        return entries(of: shown, named: nil, in: store)
            + others.flatMap { other in entries(of: other.space, named: store.space(other.space)?.name, in: store) }
    }

    private func entries(of space: SpaceID, named name: String?, in store: TabStore) -> [CommandBarTab] {
        guard let outline = store.outline(of: space, in: window) else { return [] }
        let listed =
            outline.favorites.map { ($0, Optional(0)) }
            + outline.pinned.compactMap { row in row.item.tab.map { ($0, Optional(row.depth)) } }
            + outline.ordinary.map { ($0, Int?.none) }
        return listed.compactMap { entry(of: $0.0, saveLevel: $0.1, spaceName: name, in: store) }
    }

    private func entry(of id: TabID, saveLevel: Int?, spaceName: String?, in store: TabStore) -> CommandBarTab? {
        guard let tab = store.tab(id), let content = focused(tab) ?? tab.contents.ids.first,
            let record = tab.contents[id: content]
        else { return nil }
        let facts = facts(content)
        guard !facts.isPresented, let url = facts.address ?? record.address else { return nil }
        return CommandBarTab(
            content: content, savedTitle: record.title, customTitle: tab.isSplit ? nil : tab.customTitle, url: url,
            spaceName: spaceName, activeAt: facts.activeAt ?? tab.createdAt, viewedAt: tab.viewedAt,
            isVisible: facts.isVisible, saveLevel: saveLevel, isSplit: tab.isSplit)
    }
}
