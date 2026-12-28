import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class WindowRecords {
    package let window: WindowID
    package let kind: WindowKind
    package let stores: ContextStores

    package init(window: WindowID, kind: WindowKind, stores: ContextStores) {
        self.window = window
        self.kind = kind
        self.stores = stores
    }

    package var visible: [TabStore] {
        guard kind.isPrivate else { return stores.regularStores }
        return stores.stores.values.filter { $0.context.isPrivate && $0.records.windows.contains(window) }
    }

    package var ownSpace: SpaceID? {
        kind == .regular ? nil : visible.lazy.compactMap { $0.records.ownSpace(of: self.window) }.first
    }

    package var spaces: [SpaceID] {
        kind == .regular ? stores.directory.references.map(\.space) : ownSpace.map { [$0] } ?? []
    }

    package func store(owning space: SpaceID) -> TabStore? {
        visible.first { $0.records.spaces[space] != nil }
    }

    package func store(holding content: ContentID) -> TabStore? {
        visible.first { $0.records.tabByContent[content] != nil }
    }

    package func store(holding parent: ParentID) -> TabStore? {
        switch parent {
        case .container(let key): store(owning: key.space)
        case .folder(let folder): store(holding: ItemID.folder(folder))
        }
    }

    package func store(holding item: ItemID) -> TabStore? {
        visible.first { $0.records.exists(item) }
    }

    package func space(_ id: SpaceID) -> Space? { store(owning: id)?.space(id) }

    package func context(of space: SpaceID) -> ContextID? { store(owning: space)?.context }

    package func profile(of space: SpaceID) -> ProfileID? { context(of: space)?.profile }

    package func tab(_ id: TabID) -> Tab? { store(holding: ItemID.tab(id))?.tab(id) }

    package func folder(_ id: FolderID) -> Folder? { store(holding: ItemID.folder(id))?.folder(id) }

    package func tab(holding content: ContentID) -> Tab? { store(holding: content)?.records.owner(of: content) }

    package func content(_ id: ContentID) -> Content? { store(holding: id)?.records.content(id) }

    package func key(of content: ContentID) -> ContentKey? {
        store(holding: content).map { ContentKey(context: $0.context, content: content) }
    }

    package func item(of content: ContentID) -> ItemID? { tab(holding: content).map { .tab($0.id) } }

    package func root(of content: ContentID) -> ContainerKey? {
        guard let store = store(holding: content), let tab = store.owner(of: content) else { return nil }
        return store.placement(of: tab)
    }

    package func root(of item: ItemID) -> ContainerKey? { store(holding: item)?.records.root(of: item) }

    package func space(of content: ContentID) -> SpaceID? {
        guard let store = store(holding: content), let tab = store.owner(of: content),
            let root = store.placement(of: tab), store.records.isShown(root, in: window)
        else { return nil }
        return root.space
    }

    package func space(of item: ItemID) -> SpaceID? {
        guard let store = store(holding: item), let root = store.records.root(of: item),
            store.records.isShown(root, in: window)
        else { return nil }
        return root.space
    }

    package func profile(of content: ContentID) -> ProfileID? { store(holding: content)?.context.profile }

    package func isSelectable(_ content: ContentID, in space: SpaceID) -> Bool { self.space(of: content) == space }

    package func isFavorite(_ content: ContentID) -> Bool {
        if case .favorites = root(of: content) { true } else { false }
    }

    package func isPinned(_ content: ContentID) -> Bool {
        if case .pinned = root(of: content) { true } else { false }
    }

    package func keepsAddress(_ content: ContentID) -> Bool { root(of: content)?.keepsAddress ?? false }

    package func leftAddress(of content: ContentID, at url: URL?) -> URL? {
        guard keepsAddress(content), let url, self.content(content)?.isAt(url) == false else { return nil }
        return url
    }

    package func isInSplit(_ content: ContentID) -> Bool { tab(holding: content)?.isSplit ?? false }

    package func presented(with content: ContentID) -> [ContentID] {
        tab(holding: content)?.contents.ids.elements ?? []
    }

    package func ordinaryList(in space: SpaceID) -> ContainerKey? {
        store(owning: space)?.ordinaryList(of: window, showing: space)
    }

    package func ordinaryTabs(in space: SpaceID) -> [Tab] {
        guard let store = store(owning: space), let list = store.ordinaryList(of: window, showing: space),
            list.space == space
        else { return [] }
        return store.items(in: .container(list)).compactMap { $0.tab.flatMap(store.tab) }
    }

    package func ordinary(in space: SpaceID) -> [ContentID] {
        ordinaryTabs(in: space).flatMap { $0.contents.ids.elements }
    }

    package func kept(in space: SpaceID) -> [ContentID] {
        guard let store = store(owning: space) else { return [] }
        let roots: [ContainerKey] = [.favorites(space), .pinned(space)]
        return roots.flatMap { store.records.tabs(under: .container($0)) }
            .flatMap { store.tab($0)?.contents.ids.elements ?? [] }
    }

    package func contents(in space: SpaceID) -> [ContentID] { kept(in: space) + ordinary(in: space) }

    package func folderPath(of item: ItemID) -> [FolderID] {
        guard let store = store(holding: item), let parent = store.records.parent(of: item) else { return [] }
        return store.records.folderPath(from: parent)
    }
}
