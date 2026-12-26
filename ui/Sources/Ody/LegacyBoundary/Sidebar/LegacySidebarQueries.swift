import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacySidebarQueries: SidebarQueries {
    weak var model: WindowModel?

    var shownSpace: SpaceID? { model.map { SpaceID($0.selectedSpaceID) } }

    var selection: [ItemID] {
        guard let model else { return [] }
        return model.multiSelectedItemIDs.map { Self.item($0, in: model.state) }
    }

    func outline(of space: SpaceID) -> SidebarOutline? {
        guard let model, model.state.space(space.rawValue) != nil else { return nil }
        return SidebarOutline(
            space: space, pinned: model.visiblePinnedRows(in: space.rawValue).map(Self.row),
            ordinary: model.state.unpinnedRows(in: space.rawValue).map(Self.row),
            isPinnedCollapsed: model.collapsedPinnedSpaces.contains(space.rawValue))
    }

    func current(in space: SpaceID) -> ContentID? {
        model?.selectedTabIDs[space.rawValue].map { ContentID($0) }
    }

    func tab(_ content: ContentID, in space: SpaceID) -> TabRowState? {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return nil }
        return LegacyTabRow(model: model, tab: tab, space: space.rawValue).state
    }

    func folder(_ folder: FolderID, in space: SpaceID) -> FolderRowState? {
        guard let model, let record = model.state.tree.folder(folder.rawValue) else { return nil }
        let shown = space.rawValue == model.selectedSpaceID
        var state = FolderRowState(folder: folder, title: record.title)
        state.icon = record.icon
        state.isManaged = record.gitHub != nil
        state.warning = record.gitHub?.warning.map { .init(symbol: $0.symbol, message: $0.message) }
        state.isMultiSelected = shown && model.multiSelectedItemIDs.contains(record.id)
        state.allowsHover =
            shown && model.library == nil && model.spaceCreation == nil && model.peek == nil && !model.coversWindow
        state.previews = model.previewPreferences.folders
        state.hasTabs = !model.state.tree.tabs(under: record.id).isEmpty
        state.isEditing = model.editingFolderID == record.id
        state.revealStart = model.liveFolderReveal.flatMap { $0.id == record.id ? $0.start : nil }
        state.allowsMenu = shown && model.library == nil && !model.coversWindow
        state.allowsCardMenu = model.library != nil
        return state
    }

    func split(_ tab: TabID, in space: SpaceID) -> SplitRowState? {
        guard let model, let data = model.state.splitView(tab.rawValue) else { return nil }
        let tabs = (model.state.tree[tab.rawValue]?.childIDs ?? []).compactMap(model.state.tree.tab)
        var state = SplitRowState(
            tab: tab, panes: tabs.map { .init(content: ContentID($0.id), title: model.title(for: $0)) })
        state.title = data.title
        state.icon = data.icon
        state.isSelected = tabs.contains { $0.id == model.selectedTabIDs[space.rawValue] }
        state.isPinned = tabs.first.map { model.state.isPinned($0.id) } ?? false
        state.isVertical = data.layoutOrientation == .vertical
        state.canAddPane = tabs.count < SidebarSplitViewData.maxNumberSplit
        state.wantsRename = model.renamingItemID == tab.rawValue && space.rawValue == model.selectedSpaceID
        state.destinations = model.state.spaces.map {
            .init(
                space: SpaceID($0.id), name: $0.name, isAllowed: model.canMoveItem(tab.rawValue, toSpace: $0.id))
        }
        return state
    }

    func favorites(of space: SpaceID) -> FavoritesList? {
        guard let model, model.sidebarContext == .global, let record = model.state.space(space.rawValue),
            let profile = model.state.profile(record.profileID)
        else { return nil }
        let tiles = model.state.favoriteEntries(for: record.id).compactMap { entry -> FavoritesList.Tile? in
            switch entry {
            case .tab(let tab): .init(tab: TabID(tab.id), contents: [ContentID(tab.id)])
            case .splitView(let id, let tabs): .init(tab: TabID(id), contents: tabs.map { ContentID($0.id) })
            case .folder: nil
            }
        }
        return FavoritesList(
            membership: .profile(ProfileID(profile.id)), profile: ProfileID(profile.id), tiles: tiles,
            invitesFirst: profile.dismissedFavoritesHint != true)
    }

    static func item(_ id: UUID, in state: SidebarState) -> ItemID {
        state.tree.folder(id) == nil ? .tab(TabID(id)) : .folder(FolderID(id))
    }

    private static func row(_ row: SidebarRow) -> SidebarOutline.Row {
        switch row.entry {
        case .tab(let tab):
            .init(item: .tab(TabID(tab.id)), kind: .tab(ContentID(tab.id)), depth: row.depth)
        case .folder(let folder):
            .init(
                item: .folder(FolderID(folder.id)),
                kind: .folder(isExpanded: row.isExpanded, isPeeked: row.isPeeked), depth: row.depth)
        case .splitView(let id, let tabs):
            .init(item: .tab(TabID(id)), kind: .split(tabs.map { ContentID($0.id) }), depth: row.depth)
        }
    }
}
