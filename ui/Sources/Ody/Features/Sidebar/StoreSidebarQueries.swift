import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class StoreSidebarQueries: SidebarQueries {
    private let window: WindowID
    private let stores: ContextStores
    package var membership: () -> WindowMembership = { WindowMembership(shownSpace: nil, selection: [:]) }
    package var picked: () -> [ItemID] = { [] }
    package var expanded: () -> Set<FolderID> = { [] }
    package var collapsed: () -> Set<SpaceID> = { [] }
    package var departing: (SpaceID) -> Set<TabID> = { _ in [] }
    package var invites: (ProfileID) -> Bool = { _ in false }
    package var refine: (inout TabRowState) -> Void = { _ in }
    package var refineFolder: (inout FolderRowState) -> Void = { _ in }
    package var refineSplit: (inout SplitRowState, SpaceID) -> Void = { _, _ in }

    package init(window: WindowID, stores: ContextStores) {
        self.window = window
        self.stores = stores
    }

    package var shownSpace: SpaceID? { membership().shownSpace }

    package var selection: [ItemID] { picked() }

    package func outline(of space: SpaceID) -> SidebarOutline? {
        outline(of: space, collapsing: collapsed().contains(space))
    }

    package func outline(of space: SpaceID, collapsing isCollapsed: Bool) -> SidebarOutline? {
        guard let store = stores.store(owning: space), let outline = store.outline(of: space, in: window) else {
            return nil
        }
        let shown = Set([current(in: space).flatMap(store.owner(of:))].compactMap { $0 })
        let folding = OutlineFolding(
            expanded: expanded(), kept: isCollapsed ? shown : shown.union(departing(space)),
            isPinnedCollapsed: isCollapsed)
        return SidebarOutline(outline, folding: folding, allowsPinning: store.space(space)?.isShared == true) {
            store.tab($0)?.contents.ids.elements ?? []
        }
    }

    package func current(in space: SpaceID) -> ContentID? { membership().selection[space] }

    package func tab(_ content: ContentID, in space: SpaceID) -> TabRowState? {
        guard let store = stores.store(owning: space), let owner = store.owner(of: content),
            let tab = store.tab(owner), let record = tab.contents[id: content]
        else { return nil }
        let shown = shownSpace == space
        let saved = Self.title(of: record)
        var state = TabRowState(
            content: content, title: tab.isSplit ? saved : tab.customTitle ?? saved, savedTitle: saved)
        state.hasCustomTitle = !tab.isSplit && tab.customTitle != nil
        state.icon = tab.isSplit ? nil : tab.icon
        state.isPinned = store.placement(of: owner)?.keepsAddress == true
        state.isCurrent = current(in: space) == content
        state.isSelected = state.isCurrent
        state.isMultiSelected = !state.isSelected && shown && selection.contains(.tab(owner))
        state.closeControl = state.isPinned && state.isCurrent ? .keepsPinned : .archives
        state.isMuted = record.mute == .muted
        state.isInShownSpace = shown
        state.allowsMenu = shown
        refine(&state)
        return state
    }

    package func folder(_ folder: FolderID, in space: SpaceID) -> FolderRowState? {
        guard let store = stores.store(owning: space), let record = store.folder(folder) else { return nil }
        let shown = shownSpace == space
        var state = FolderRowState(folder: folder, title: record.title)
        state.icon = record.icon
        state.isManaged = record.isManaged
        state.isMultiSelected = shown && selection.contains(.folder(folder))
        state.allowsHover = shown
        state.hasTabs = Self.holdsTab(folder, in: store)
        state.allowsMenu = shown
        let inside = ParentID.folder(folder)
        state.canNest = store.rejection(of: [.insertFolder(Folder(id: FolderID(UUID())), into: inside, at: 0)]) == nil
        state.holdsItems = !store.items(in: inside).isEmpty
        state.allowsGrouping = store.space(space)?.isShared == true
        state.home = store.records.root(of: inside)?.space
        state.destinations = stores.directory.references.compactMap { reference in
            stores.store(reference.context)?.space(reference.space).map {
                SpaceDestination(space: reference.space, name: $0.name)
            }
        }
        refineFolder(&state)
        return state
    }

    package func split(_ tab: TabID, in space: SpaceID) -> SplitRowState? {
        guard let store = stores.store(owning: space), let record = store.tab(tab), record.isSplit else {
            return nil
        }
        var state = SplitRowState(
            tab: tab, panes: record.contents.map { .init(content: $0.id, title: Self.title(of: $0)) })
        state.title = record.customTitle
        state.icon = record.icon
        state.isSelected = current(in: space).map { record.contents[id: $0] != nil } ?? false
        state.isPinned = store.placement(of: tab)?.keepsAddress == true
        state.isVertical = record.layout?.orientation == .vertical
        state.canAddPane = record.contents.count < Tab.contentLimit
        state.destinations = stores.directory.references.compactMap { reference in
            guard let target = stores.store(reference.context)?.space(reference.space) else { return nil }
            let list = ParentID.container(.ordinary(reference.space, window))
            return .init(
                space: reference.space, name: target.name,
                isAllowed: reference.context == store.context && store.canMove([.tab(tab)], to: list))
        }
        refineSplit(&state, space)
        return state
    }

    package func favorites(of space: SpaceID) -> FavoritesList? {
        guard let store = stores.store(owning: space), let outline = store.outline(of: space, in: window),
            store.space(space)?.isShared == true
        else { return nil }
        return FavoritesList(
            membership: .space(space), profile: store.context.profile,
            tiles: outline.favorites.map { tab in
                .init(tab: tab, contents: store.tab(tab)?.contents.ids.elements ?? [])
            }, invitesFirst: invites(store.context.profile))
    }

    package func accepts(_ payload: DropPayload, at placement: DropPlacement) -> Bool {
        guard let plan else { return false }
        switch payload {
        case .items(let grab): return plan.steps(for: grab, at: placement) != nil
        case .link: return plan.accepts(linkAt: placement)
        }
    }

    package func joinCount(_ grab: SidebarGrab, onto row: ItemID) -> Int {
        row.tab.flatMap { target in plan?.joined(grab, onto: target).count } ?? 0
    }

    private var plan: SidebarDropPlan? {
        guard let space = shownSpace, let store = stores.store(owning: space) else { return nil }
        return SidebarDropPlan(store: store, window: window, shown: current(in: space).flatMap(store.owner(of:)))
    }

    private static func title(of content: Content) -> String {
        content.title.isEmpty ? content.address?.host() ?? "Untitled" : content.title
    }

    private static func holdsTab(_ folder: FolderID, in store: TabStore) -> Bool {
        store.items(in: .folder(folder)).contains { item in
            switch item {
            case .tab: true
            case .folder(let inner): holdsTab(inner, in: store)
            }
        }
    }
}
