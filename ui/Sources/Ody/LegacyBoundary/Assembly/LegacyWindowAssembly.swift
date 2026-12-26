import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyWindowAssembly {
    let features: WindowFeatures
    private let spaceHost = LegacySpaceHost()
    private let handlers: LegacyCommandHandlers
    private let commandBarSource: LegacyCommandBarSource
    private let commandBarHost = LegacyCommandBarHost()
    private let navigationHost = LegacyNavigationHost()
    private let switcherHost = LegacySwitcherHost()
    private let peekHost = LegacyPeekHost()
    private let littleHost = LegacyLittleHost()
    private weak var model: WindowModel?

    init(store: SidebarStore, engine: any BrowserApplication, window: WindowID) {
        let undo = DeferredUndo()
        let layout = WindowLayoutActions()
        let spaces = SpaceEditorController(
            records: LegacySpaceRecords(store: store), conversion: AppKitThemeColors(), undo: undo)
        spaces.host = spaceHost
        let spaceCommands = SpaceCommands(editor: spaces)
        spaceCommands.host = spaceHost
        commandBarSource = LegacyCommandBarSource(store: store)
        let commandBar = CommandBarController(
            source: commandBarSource, picks: store.commandBarPicks, profileStates: store.commandBarProfileStates)
        commandBar.host = commandBarHost
        let navigation = NavigationController(
            waiting: WindowWaitingNavigations(window: window, all: store.features.waitingNavigations))
        navigation.host = navigationHost
        let find = FindController()
        find.host = navigationHost
        let peek = PeekController()
        let little = LittleController(host: littleHost)
        let handlers = LegacyCommandHandlers(engine: engine, layout: layout)
        self.handlers = handlers
        let situation = LegacyWindowSituation()
        let commands = WindowCommands(
            handlers: handlers.all(
                navigation: navigation, find: find, spaces: spaceCommands, commandBar: commandBar, peek: peek,
                little: little)
        ) {
            situation.current
        }
        self.situation = situation
        features = WindowFeatures(
            undo: undo, layout: layout, commands: commands,
            profiles: LegacyProfileQueries(store: store, engine: engine), spaces: spaces, commandBar: commandBar,
            navigation: navigation, find: find, switcherCards: switcherHost, peek: peek, little: little,
            permissionPrompt: PermissionPrompt(requests: store.features.requests.permissions))
    }

    private let situation: LegacyWindowSituation

    func attach(_ model: WindowModel) {
        spaceHost.model = model
        commandBarSource.model = model
        commandBarHost.model = model
        navigationHost.model = model
        switcherHost.model = model
        features.switcher.host = switcherHost
        peekHost.model = model
        littleHost.model = model
        features.peek.host = peekHost
        features.siteSettings.attach(model)
        let earlier = model.presentation.changed
        model.presentation.changed = { [waiting = features.navigation.waiting] change in
            earlier(change)
            waiting.presentationChanged(change)
        }
        handlers.attach(model)
        situation.model = model
    }
}
