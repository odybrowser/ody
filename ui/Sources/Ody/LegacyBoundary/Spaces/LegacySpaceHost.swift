import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacySpaceHost: SpaceEditorHost, SpaceCommandHost {
    weak var model: WindowModel?

    var editsSpaces: Bool { model?.sidebarContext == .global }

    var shownSpace: SpaceID? { model.map { SpaceID($0.selectedSpaceID) } }

    var windowSpaces: [SpaceID] { model?.spaces.map { SpaceID($0.id) } ?? [] }

    var showsSpaceManager: Bool { model?.library == .spaces }
    var changesProfiles: Bool { true }

    func leaveForSpaceCreation() { model?.leaveForSpaceCreation() }

    func spaceCreationChanged() { model?.spaceCreationChanged() }

    func show(_ space: SpaceID) { model?.selectSpace(space.rawValue) }

    func move(_ items: [ItemID], to space: SpaceID) {
        model?.moveItems(items.map(LegacySidebarCommands.id), toSpace: space.rawValue)
    }

    func showSpace(at index: Int) { model?.selectSpace(at: index) }

    func showAdjacentSpace(_ offset: Int) { model?.selectAdjacentSpace(offset) }

    func setSpaceManagerShown(_ shown: Bool) {
        if shown { model?.viewLibrary(.spaces) } else { model?.exitLibrary() }
    }

    func askName(of space: SpaceID) {
        guard let model, let window = model.window, let entry = model.features.spaces.space(space) else { return }
        TextInputDialog.renameSpace(entry, on: window, with: model.features.spaces)
    }

    func askProfile(of space: SpaceID) {
        guard let model, let space = model.state.space(space.rawValue) else { return }
        ProfileDialogUtils.changeProfile(of: space, in: model)
    }

    func askNewProfile(for space: SpaceID) {
        if let model { ProfileDialogUtils.createProfile(checking: [space.rawValue], in: model) }
    }

    func confirmProfile(_ profile: ProfileID, of space: SpaceID) {
        if let model { ProfileDialogUtils.confirmSwitch([space.rawValue], to: profile.rawValue, in: model) }
    }

    func export(_ space: SpaceID, into destination: SpaceID) {
        model?.turnSpaceIntoFolder(space.rawValue, in: destination.rawValue)
    }

    func confirmDeletion(of space: SpaceID) {
        guard let model, let space = model.state.space(space.rawValue) else { return }
        SpaceDeletion.confirm(space, in: model)
    }
}
