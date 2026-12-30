import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StoreSpaceHost: SpaceEditorHost, SpaceCommandHost {
    weak var scope: WindowScope?

    var editsSpaces: Bool { scope?.kind == .regular }
    var shownSpace: SpaceID? { scope?.selection.shownSpace }
    var windowSpaces: [SpaceID] { scope?.records.spaces ?? [] }
    var showsSpaceManager: Bool { scope?.library.section == .spaces }
    var changesProfiles: Bool { false }

    func leaveForSpaceCreation() {
        scope?.features.commandBar.close()
        scope?.library.exit()
    }

    func spaceCreationChanged() {
        scope?.features.commandBar.selectionChanged()
        scope?.presentationChanged()
    }

    func show(_ space: SpaceID) { scope?.switching.selectSpace(space) }

    func move(_ items: [ItemID], to space: SpaceID) { scope?.moves.move(items, to: space) }

    func created(movingItems: Bool) { scope?.usage.note(.spaceCreated(movingItems ? .movedItems : .editor)) }

    func showSpace(at index: Int) { scope?.switching.selectSpace(at: index) }

    func showAdjacentSpace(_ offset: Int) { scope?.switching.selectAdjacentSpace(offset) }

    func setSpaceManagerShown(_ shown: Bool) {
        if shown { scope?.library.view(.spaces) } else { scope?.library.exit() }
    }

    func askName(of space: SpaceID) {
        guard let scope, let window = scope.window, let entry = scope.features.spaces.space(space) else { return }
        TextInputDialog.renameSpace(entry, on: window, with: scope.features.spaces)
    }

    func askProfile(of space: SpaceID) {}

    func askNewProfile(for space: SpaceID) { scope?.spaces.askNewProfile(selecting: false) }

    func confirmProfile(_ profile: ProfileID, of space: SpaceID) {}

    func export(_ space: SpaceID, into destination: SpaceID) { scope?.spaces.export(space, into: destination) }

    func canDelete(_ space: SpaceID) -> Bool { scope?.spaces.canDelete(space) ?? false }
    func confirmDeletion(of space: SpaceID) { scope?.spaces.confirmDeletion(of: space) }
}

@MainActor
final class StoreSpacePagesHost: SpacePagesHost {
    weak var scope: WindowScope?

    var spaces: [SpaceEntry] {
        guard let scope else { return [] }
        return scope.records.spaces.compactMap { id in
            guard let store = scope.records.store(owning: id), let space = store.space(id) else { return nil }
            return SpaceEntry(
                id: id, name: space.name, icon: space.icon, profile: store.context.profile, theme: space.theme,
                isShared: space.isShared)
        }
    }

    var shownSpace: SpaceID { scope?.selection.shownSpace ?? SpaceID(UUID()) }

    var kind: SidebarKind? {
        switch scope?.kind {
        case .regular: .main
        case .incognito: .incognito
        case .standalone: .standalone
        default: nil
        }
    }

    var coversWindow: Bool { scope?.front.coversWindow ?? false }
    var showsLibrary: Bool { scope?.library.section != nil }
    var window: NSWindow? { scope?.window }
    var editingFolder: UUID? { scope?.state.editingFolder?.rawValue }
    var reveals: Int { scope?.state.reveals ?? 0 }

    var revealedRow: UUID? {
        guard let scope, let item = scope.selection.current.flatMap(scope.records.item(of:)) else { return nil }
        return item.tab?.rawValue
    }

    func select(_ space: SpaceID) {
        if space != scope?.selection.shownSpace { scope?.usage.note(.feature(.spaces)) }
        scope?.switching.selectSpace(space)
    }

    func togglePinnedSection(of space: SpaceID) { scope?.state.togglePinned(of: space) }

    func hasTabs(in space: SpaceID) -> Bool { !(scope?.records.contents(in: space).isEmpty ?? true) }

    func clearTabs(in space: SpaceID) { scope?.closing.clearTabs(in: space) }

    func clearsAllTabs(in space: SpaceID) -> Bool { scope?.closing.clearsAllTabs(in: space) ?? false }

    func moveAllToMainWindow(into space: SpaceID) { scope?.moves.moveAllToRegularWindow(into: space) }

    func cardRows(of space: SpaceID) -> SpaceCardRows {
        guard let scope else { return SpaceCardRows(pinned: [], ordinary: []) }
        return SpaceCardRows(
            pinned: scope.sidebarQueries.outline(of: space, collapsing: false)?.pinned ?? [],
            ordinary: scope.records.ordinary(in: space))
    }

    func askNewProfileForCreation() { scope?.spaces.askNewProfile(selecting: true) }
}
