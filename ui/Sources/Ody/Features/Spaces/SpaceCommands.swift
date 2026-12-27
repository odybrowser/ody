import OdyApplication
import OdyDomain

@MainActor
package final class SpaceCommands: CommandHandling {
    private let editor: SpaceEditorController
    package weak var host: (any SpaceCommandHost)?

    package init(editor: SpaceEditorController) {
        self.editor = editor
    }

    package func state(of command: SpaceCommand) -> CommandState {
        guard let host else { return .disabled }
        switch command {
        case .new, .next, .previous, .manage, .newProfileFor: return .enabled
        case .renameSpace(let space), .editThemeOf(let space): return .enabled(editor.space(space)?.isShared == true)
        case .newProfile: return CommandState(isEnabled: true, isHidden: false)
        case .rename, .editTheme, .changeProfile:
            return CommandState(
                isEnabled: host.shownSpace != nil && (command != .changeProfile || host.changesProfiles),
                isHidden: command == .changeProfile ? false : nil)
        case .toggleManager: return .enabled(host.windowSpaces.count > 1)
        case .show(let index):
            let spaces = host.windowSpaces
            return CommandState(
                isEnabled: true, isOn: spaces.indices.contains(index) && spaces[index] == host.shownSpace)
        case .setProfile(let profile, let space):
            guard host.changesProfiles, let entry = editor.space(space), entry.isShared else { return .disabled }
            return CommandState(isEnabled: true, isOn: entry.profile == profile)
        case .export(let space, let destination):
            return .enabled(editor.space(space)?.isShared == true && space != destination)
        case .delete(let space):
            return .enabled(editor.space(space)?.isShared == true && editor.spaces.count > 1)
        }
    }

    package func perform(_ command: SpaceCommand) {
        guard let host else { return }
        switch command {
        case .new: editor.beginCreation(after: host.shownSpace)
        case .rename: host.shownSpace.map(host.askName)
        case .editTheme: host.shownSpace.map { editor.presentStyleEditor(for: $0, from: .sidebar) }
        case .changeProfile: host.shownSpace.map(host.askProfile)
        case .newProfile: host.shownSpace.map(host.askNewProfile)
        case .next: host.showAdjacentSpace(1)
        case .previous: host.showAdjacentSpace(-1)
        case .toggleManager: host.setSpaceManagerShown(!host.showsSpaceManager)
        case .manage: host.setSpaceManagerShown(true)
        case .show(let index): host.showSpace(at: index)
        case .setProfile(let profile, let space): host.confirmProfile(profile, of: space)
        case .newProfileFor(let space): host.askNewProfile(for: space)
        case .export(let space, let destination): host.export(space, into: destination)
        case .delete(let space): host.confirmDeletion(of: space)
        case .renameSpace(let space): host.askName(of: space)
        case .editThemeOf(let space): editor.presentStyleEditor(for: space, from: .sidebar)
        }
    }
}
