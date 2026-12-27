import OdyDomain
import OdyIdentity

@MainActor
package protocol ContentRuntime: AnyObject {
    func entry(of key: ContentKey) -> ContentIndex.Entry?
    func failed(_ key: ContentKey) -> Bool
}

extension WindowCoordinator: ContentRuntime {
    package func entry(of key: ContentKey) -> ContentIndex.Entry? { index.contents[key] }
}

@MainActor
package final class StorePresentationSource: PresentationSource {
    private let window: WindowID
    private let stores: ContextStores
    private weak var runtime: (any ContentRuntime)?
    package var refine: (PageID) -> PaneAvailability? = { _ in nil }

    package init(window: WindowID, stores: ContextStores, runtime: any ContentRuntime) {
        self.window = window
        self.stores = stores
        self.runtime = runtime
    }

    package func tab(_ id: TabID) -> PresentedTab? {
        for store in stores.stores.values {
            if let tab = store.tab(id), isVisible(tab, in: store) { return PresentedTab(tab, in: store.context) }
        }
        return nil
    }

    package func tab(showing content: ContentID) -> PresentedTab? {
        for store in stores.stores.values {
            if let tab = store.owner(of: content).flatMap(store.tab), isVisible(tab, in: store) {
                return PresentedTab(tab, in: store.context)
            }
        }
        return nil
    }

    package func availability(of content: ContentID, in context: ContextID) -> PaneAvailability {
        let key = ContentKey(context: context, content: content)
        guard let entry = runtime?.entry(of: key) else {
            return runtime?.failed(key) == true ? .failed : .unloaded
        }
        if entry.holder != window { return entry.page == nil ? .unloaded : .held(by: entry.holder) }
        guard let page = entry.page else { return .creating }
        return refine(page) ?? .live(page)
    }

    package func commit(_ layout: TabLayout, of tab: PresentedTab) -> Bool {
        guard let store = stores.store(tab.context) else { return false }
        return (try? store.commit(.setLayout(tab.id, layout))) != nil
    }

    private func isVisible(_ tab: Tab, in store: TabStore) -> Bool {
        guard let root = store.placement(of: tab.id) else { return false }
        return root.window.map { $0 == window } ?? true
    }
}
