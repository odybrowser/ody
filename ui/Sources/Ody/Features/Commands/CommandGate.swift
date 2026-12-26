import OdyApplication

package enum CommandGate {
    package static func target(of command: WindowCommand, in situation: WindowSituation) -> WindowCommand {
        situation.surface == .little && command == .peek(.expand) ? .little(.openInDestination) : command
    }

    package static func restriction(on command: WindowCommand, in situation: WindowSituation) -> CommandState? {
        if situation.isAnswering, !answersItself(command) { return .disabled }
        if situation.isCreatingSpace, editsSpaces(command) { return .disabled }
        switch situation.surface {
        case .regular: return nil
        case .standalone: return outsideRegular(command)
        case .little:
            return outsideRegular(command) ?? (little.contains(command) || selectsTab(command) ? .disabled : nil)
        case .incognito: return outsideRegular(command) ?? incognito[command]
        }
    }

    private static func answersItself(_ command: WindowCommand) -> Bool {
        switch command {
        case .little, .chrome, .peek, .spaces(.setProfile), .spaces(.newProfileFor), .spaces(.export), .spaces(.delete),
            .spaces(.manage), .spaces(.renameSpace), .spaces(.editThemeOf), .outline(.newFolderIn),
            .outline(.toggleGitHubFolder):
            true
        default: false
        }
    }

    private static func editsSpaces(_ command: WindowCommand) -> Bool {
        switch command {
        case .spaces(.new), .spaces(.rename), .spaces(.editTheme), .spaces(.changeProfile), .outline(.newFolder): true
        default: false
        }
    }

    private static func selectsTab(_ command: WindowCommand) -> Bool {
        switch command {
        case .tabs(.select), .tabs(.selectLast): true
        default: false
        }
    }

    private static func outsideRegular(_ command: WindowCommand) -> CommandState? {
        switch command {
        case .spaces(.changeProfile), .spaces(.newProfile): .hidden
        case .spaces(.new), .spaces(.rename), .spaces(.editTheme), .spaces(.toggleManager), .spaces(.next),
            .spaces(.previous), .spaces(.show), .tabs(.togglePin), .tabs(.toggleFavorite), .tabs(.resetPinned),
            .outline(.togglePinnedSection), .outline(.newFolder):
            .disabled
        default: nil
        }
    }

    private static let little: Set<WindowCommand> = [
        .tabs(.selectNext), .tabs(.selectPrevious), .outline(.focusSidebar), .tabs(.clearUnpinned),
        .outline(.toggleSidebar), .library(.toggleArchive), .tabs(.restoreLastClosed), .library(.toggle),
        .library(.toggleDownloads), .outline(.revealCurrentTab), .library(.viewMedia), .tabs(.rename),
        .tabs(.duplicate), .extensions(.openPicker),
    ]

    private static let incognito: [WindowCommand: CommandState] = [
        .extensions(.add): .disabled, .extensions(.manage): .disabled,
        .library(.toggle): CommandState(isEnabled: false, title: "Open Library…"),
        .library(.toggleDownloads): CommandState(isEnabled: false, title: "View Downloads…"),
        .library(.toggleArchive): CommandState(isEnabled: false, title: "View Archive…"),
        .library(.clearArchive): .disabled, .tabs(.clearUnpinned): .disabled, .library(.viewMedia): .disabled,
    ]
}
