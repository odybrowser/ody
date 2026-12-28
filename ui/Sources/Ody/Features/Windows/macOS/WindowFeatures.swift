import ODK
import OdyApplication
import OdyDialogs
import OdyProfiles
import OdySwitcher
import OdyUpdates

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
    let reloadNudge = ReloadNudgeController()
    let switcher = SwitcherController()
    let peek: PeekController
    let little: LittleController
    let permissionPrompt: PermissionPrompt<PagePermissionRequest>
    let savePrompts = SavePrompts()
    let toasts = ToastCenter()
    let focus = FocusRouter()
    let peekTransition = PeekTransition()
    let extensions: WindowExtensions
    let developer: DeveloperController
    let switcherCards: any SwitcherCards
    let previews: SidebarPreviewsController
    let capture: CaptureController
    let media: PictureInPicture
    let updates: SoftwareUpdate
    let chrome: any PageChrome
    let panes: any SplitPaneActions
    let requests: PageRequestCenter
    let spacePages: any SpacePagesHost

    init(
        undo: DeferredUndo, layout: WindowLayoutActions, commands: WindowCommands, profiles: any ProfileQueries,
        spaces: SpaceEditorController, commandBar: CommandBarController, navigation: NavigationController,
        find: FindController, switcherCards: any SwitcherCards, peek: PeekController, little: LittleController,
        permissionPrompt: PermissionPrompt<PagePermissionRequest>, extensions: WindowExtensions,
        developer: DeveloperController, previews: SidebarPreviewsController, capture: CaptureController,
        media: PictureInPicture, updates: SoftwareUpdate, chrome: any PageChrome, panes: any SplitPaneActions,
        requests: PageRequestCenter, spacePages: any SpacePagesHost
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
        self.extensions = extensions
        self.developer = developer
        self.previews = previews
        self.capture = capture
        self.media = media
        self.updates = updates
        self.chrome = chrome
        self.panes = panes
        self.requests = requests
        self.spacePages = spacePages
    }
}
