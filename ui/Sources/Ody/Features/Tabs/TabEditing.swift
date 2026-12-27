import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class TabEditing {
    private let records: WindowRecords
    private let selection: WindowSelection

    package init(records: WindowRecords, selection: WindowSelection) {
        self.records = records
        self.selection = selection
    }

    package func setIcon(_ icon: String?, of content: ContentID) {
        guard let tab = records.tab(holding: content)?.id else { return }
        _ = try? records.store(holding: content)?.commit(.setTabIcon(tab, to: icon))
    }

    package func rename(_ content: ContentID, to title: String) {
        guard let tab = records.tab(holding: content)?.id else { return }
        _ = try? records.store(holding: content)?.commit(.renameTab(tab, to: title))
    }

    package func togglePin() {
        guard let content = selection.current, let store = records.store(holding: content),
            let tab = store.owner(of: content), let root = store.placement(of: tab),
            store.space(root.space)?.isShared == true
        else { return }
        switch root {
        case .pinned:
            guard let list = records.ordinaryList(in: root.space) else { return }
            let index = store.tab(tab)?.isSplit == true ? 0 : nil
            _ = try? store.commit(.moveItems([.tab(tab)], to: .container(list), at: index))
        case .ordinary: _ = try? store.commit(.moveItems([.tab(tab)], to: .container(.pinned(root.space)), at: nil))
        case .favorites: break
        }
    }

    package func toggleFavorite() {
        guard let content = selection.current else { return }
        if records.isFavorite(content) { unfavorite(content) } else { favorite(content, at: nil) }
    }

    package func unfavorite(_ content: ContentID) {
        guard records.isFavorite(content), let store = records.store(holding: content),
            let tab = store.owner(of: content), let list = records.ordinaryList(in: selection.shownSpace)
        else { return }
        _ = try? store.commit(.moveItems([.tab(tab)], to: .container(list), at: 0))
    }

    package func favorite(_ content: ContentID, at index: Int?) {
        guard let store = records.store(holding: content), let tab = store.owner(of: content),
            let space = records.space(of: content), store.space(space)?.isShared == true
        else { return }
        _ = try? store.commit(.moveItems([.tab(tab)], to: .container(.favorites(space)), at: index))
    }
}
