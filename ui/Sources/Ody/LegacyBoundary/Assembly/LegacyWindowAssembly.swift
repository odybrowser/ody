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
    private let extensionsHost: LegacyExtensionsHost
    private let developerHost: LegacyDeveloperHost
    private let previewsHost = LegacySidebarPreviewsHost()
    private let captureHost = LegacyCaptureHost()
    private let pageChrome: LegacyPageChrome
    private let paneActions = LegacySplitPaneActions()
    private let toastHost = LegacyToastHost()
    private let spacePages = LegacySpacePagesHost()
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
        let extensions = WindowExtensions()
        let developer = DeveloperController()
        extensionsHost = LegacyExtensionsHost(engine: engine)
        developerHost = LegacyDeveloperHost(engine: engine)
        let handlers = LegacyCommandHandlers(layout: layout)
        let capture = CaptureController(library: store.features.captures)
        pageChrome = LegacyPageChrome(barColors: store.topBarColors, keyBindings: store.keyBindings)
        self.handlers = handlers
        let situation = LegacyWindowSituation()
        let commands = WindowCommands(
            handlers: handlers.all(
                navigation: navigation, find: find, spaces: spaceCommands, commandBar: commandBar, peek: peek,
                little: little, developer: developer, extensions: extensions, capture: capture)
        ) {
            situation.current
        }
        self.situation = situation
        features = WindowFeatures(
            undo: undo, layout: layout, commands: commands,
            profiles: LegacyProfileQueries(store: store, engine: engine), spaces: spaces, commandBar: commandBar,
            navigation: navigation, find: find, switcherCards: switcherHost, peek: peek, little: little,
            permissionPrompt: PermissionPrompt(requests: store.features.requests.permissions),
            extensions: extensions, developer: developer,
            previews: SidebarPreviewsController(accounts: store.features.accounts),
            capture: capture, media: store.features.media, updates: store.features.updates, chrome: pageChrome,
            panes: paneActions, requests: store.features.requests, spacePages: spacePages)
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
        extensionsHost.model = model
        features.extensions.host = extensionsHost
        developerHost.model = model
        features.developer.host = developerHost
        features.peek.host = peekHost
        previewsHost.model = model
        features.previews.host = previewsHost
        captureHost.model = model
        pageChrome.model = model
        paneActions.model = model
        toastHost.model = model
        spacePages.model = model
        features.toasts.host = toastHost
        features.capture.host = captureHost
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
