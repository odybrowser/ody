import AppKit
import OdyApplication
import OdyDomain

@MainActor
final class LegacySpacePagesHost: SpacePagesHost {
    weak var model: WindowModel?

    var spaces: [SpaceEntry] {
        guard let model else { return [] }
        return model.spaces.map { SpaceEntry($0, isShared: model.state.isGlobal($0.id)) }
    }

    var shownSpace: SpaceID { SpaceID(model?.selectedSpaceID ?? UUID()) }

    var kind: SidebarKind? {
        switch model?.sidebarContext {
        case .global: .main
        case .incognito: .incognito
        case .standalone: .standalone
        case nil: nil
        }
    }

    var coversWindow: Bool { model?.coversWindow ?? false }
    var showsLibrary: Bool { model?.library != nil }
    var window: NSWindow? { model?.window }
    var editingFolder: UUID? { model?.editingFolderID }
    var reveals: Int { model?.sidebarReveals ?? 0 }
    var revealedRow: UUID? { model?.selectedRowID }

    func select(_ space: SpaceID) { model?.selectSpace(space.rawValue) }
    func togglePinnedSection(of space: SpaceID) { model?.togglePinnedSection(of: space.rawValue) }
    func hasTabs(in space: SpaceID) -> Bool { model.map { !$0.state.tabs(in: space.rawValue).isEmpty } ?? false }
    func clearTabs(in space: SpaceID) { model?.clearTabs(in: space.rawValue) }
    func clearsAllTabs(in space: SpaceID) -> Bool { model?.clearsAllTabs(in: space.rawValue) ?? false }
    func moveAllToMainWindow(into space: SpaceID) { model?.moveAllItemsToGlobalWindow(toSpace: space.rawValue) }

    func cardRows(of space: SpaceID) -> SpaceCardRows {
        guard let model else { return SpaceCardRows(pinned: [], ordinary: []) }
        let state = model.state
        return SpaceCardRows(
            pinned: model.visiblePinnedRows(in: space.rawValue, sectionCollapsed: false).map {
                LegacySidebarQueries.row($0, in: space, of: state)
            }, ordinary: state.tabs(in: space.rawValue, pinned: false).map { ContentID($0.id) })
    }

    func askNewProfileForCreation() {
        if let model { ProfileDialogUtils.createProfileForSpaceCreation(in: model) }
    }
}
