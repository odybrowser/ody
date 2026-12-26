import ODK
import OdyApplication

@MainActor
final class WindowFeatures {
    let undo: DeferredUndo
    let layout: WindowLayoutActions
    let commands: WindowCommands
    let profiles: any ProfileQueries
    let spaces: SpaceEditorController
    let commandBar: CommandBarController
    let navigation: NavigationController
    let find: FindController
    let siteSettings = SiteSettingsController()
    let switcher = SwitcherController()
    let peek: PeekController
    let little: LittleController
    let permissionPrompt: PermissionPrompt<PagePermissionRequest>
    let savePrompts = SavePrompts()
    let switcherCards: any SwitcherCards

    init(
        undo: DeferredUndo, layout: WindowLayoutActions, commands: WindowCommands, profiles: any ProfileQueries,
        spaces: SpaceEditorController, commandBar: CommandBarController, navigation: NavigationController,
        find: FindController, switcherCards: any SwitcherCards, peek: PeekController, little: LittleController,
        permissionPrompt: PermissionPrompt<PagePermissionRequest>
    ) {
        self.undo = undo
        self.layout = layout
        self.commands = commands
        self.profiles = profiles
        self.spaces = spaces
        self.commandBar = commandBar
        self.navigation = navigation
        self.find = find
        self.switcherCards = switcherCards
        self.peek = peek
        self.little = little
        self.permissionPrompt = permissionPrompt
    }
}
