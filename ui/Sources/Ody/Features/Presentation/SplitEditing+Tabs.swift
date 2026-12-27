import Foundation
import OdyDomain
import OdyIdentity

extension SplitEditing {
    package func separate(_ content: ContentID) {
        guard let store = records.store(holding: content) else { return }
        let parted = TabID(store.tab(TabID(content.rawValue)) == nil ? content.rawValue : UUID())
        _ = try? store.commit(.separate(content, into: parted))
        switching.select(content)
    }

    package func separateAll(_ tab: TabID) {
        guard let store = records.store(holding: ItemID.tab(tab)), let record = store.tab(tab) else { return }
        let edits = record.contents.ids.dropFirst().reversed().map { content in
            TabEdit.separate(
                content, into: TabID(store.tab(TabID(content.rawValue)) == nil ? content.rawValue : UUID()))
        }
        _ = try? store.commit(Array(edits))
    }

    package func movePane(_ content: ContentID, by offset: Int) {
        guard let store = records.store(holding: content),
            let index = records.tab(holding: content)?.contents.index(id: content)
        else { return }
        _ = try? store.commit(.moveContent(content, to: index + offset))
    }

    package func flip(_ tab: TabID) {
        guard let store = records.store(holding: ItemID.tab(tab)), let record = store.tab(tab), record.isSplit else {
            return
        }
        var layout = record.layout ?? TabLayout()
        layout.orientation = layout.orientation == .horizontal ? .vertical : .horizontal
        _ = try? store.commit(.setLayout(tab, layout))
    }

    package func setIcon(_ icon: String?, of tab: TabID) {
        _ = try? records.store(holding: ItemID.tab(tab))?.commit(.setTabIcon(tab, to: icon))
    }

    package func rename(_ tab: TabID, to title: String) {
        _ = try? records.store(holding: ItemID.tab(tab))?.commit(.renameTab(tab, to: title))
    }

    package func resetNameAndIcon(_ tab: TabID) {
        _ = try? records.store(holding: ItemID.tab(tab))?.commit([.renameTab(tab, to: ""), .setTabIcon(tab, to: nil)])
    }

    package func duplicate(_ tab: TabID) {
        guard let store = records.store(holding: ItemID.tab(tab)), let record = store.tab(tab),
            let parent = store.records.parent(of: .tab(tab)),
            let index = store.items(in: parent).firstIndex(of: .tab(tab))
        else { return }
        var copy = record.recreated()
        copy.customTitle = record.customTitle
        copy.icon = record.icon
        copy.viewedAt = .now
        guard (try? store.commit(.insertTab(copy, into: parent, at: index + 1))) != nil else { return }
        for content in copy.contents.ids {
            state.created(content)
            pages.ensure(content, restoring: nil)
        }
    }

    package func selectSplit(_ tab: TabID) {
        if let content = presentation.focusedContent(of: tab) { switching.select(content) }
    }
}
