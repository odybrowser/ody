import ODK
import OdyApplication
import OdyDialogs
import OdyDomain
import OdyIdentity
import OdySwitcher

@MainActor
final class WindowHosts {
    let features: WindowFeatures
    var library: StoreLibraryHost?
    private let spaceHost = StoreSpaceHost()
    private let spacePages = StoreSpacePagesHost()
    private let tabs = StoreTabCommands()
    private let panes = StorePaneCommands()
    private let outline = StoreOutlineCommands()
    private let libraryCommands = StoreLibraryCommands()
    private let chrome = StoreChromeCommands()
    private let commandBarSource: StoreCommandBarSource
    private let commandBarHost = StoreCommandBarHost()
    private let navigationHost = StoreNavigationHost()
    private let switcherHost = StoreSwitcherHost()
    private let peekHost = StorePeekHost()
    private let littleHost = StoreLittleHost()
    private let extensionsHost: StoreExtensionsHost
    private let developerHost: StoreDeveloperHost
    private let previewsHost = StoreSidebarPreviewsHost()
    private let captureHost: StoreCaptureHost
    private let pageChrome: StorePageChrome
    private let paneActions = StoreSplitPaneActions()
    private let toastHost = StoreToastHost()
    private let situation = Situation()

    @MainActor
    private final class Situation {
        weak var scope: WindowScope?

        var current: WindowSituation {
            guard let scope else {
                return WindowSituation(surface: .regular, isAnswering: false, isCreatingSpace: false)
            }
            let surface: WindowSituation.Surface =
                switch scope.kind {
                case .regular: .regular
                case .incognito: .incognito
                case .standalone: .standalone
                case .little: .little
                }
            let features = scope.features
            return WindowSituation(
                surface: surface, isAnswering: features.shownDialog != nil || features.shownExtensionRequest != nil,
                isCreatingSpace: features.spaces.creation != nil)
        }
    }

    init(app: ApplicationScope, window: WindowID, kind: WindowKind) {
        let undo = DeferredUndo()
        let layout = WindowLayoutActions()
        let stores = app.stores
        let spaces = SpaceEditorController(
            records: StoreSpaceRecords(stores: stores), conversion: AppKitThemeColors(), undo: undo)
        spaces.host = spaceHost
        let spaceCommands = SpaceCommands(editor: spaces)
        spaceCommands.host = spaceHost
        commandBarSource = StoreCommandBarSource(window: window, stores: stores)
        let commandBar = CommandBarController(
            source: commandBarSource, picks: app.commandBarPicks, profileStates: app.commandBarProfileStates)
        commandBar.host = commandBarHost
        let navigation = NavigationController(
            waiting: WindowWaitingNavigations(window: window, all: app.features.waitingNavigations))
        navigation.host = navigationHost
        let find = FindController()
        find.host = navigationHost
        let peek = PeekController()
        let little = LittleController(host: littleHost)
        let extensions = WindowExtensions()
        let developer = DeveloperController()
        extensionsHost = StoreExtensionsHost(engine: app.engine)
        developerHost = StoreDeveloperHost(engine: app.engine)
        captureHost = StoreCaptureHost(topBarColors: app.topBarColors)
        let capture = CaptureController(library: app.features.captures)
        pageChrome = StorePageChrome(barColors: app.topBarColors, keyBindings: app.keyBindings)
        let situation = situation
        let commands = WindowCommands(
            handlers: WindowCommandHandlers(
                navigation: navigation, find: find, commandBar: commandBar, tabs: tabs, panes: panes,
                outline: outline, spaces: spaceCommands, library: libraryCommands, peek: peek, capture: capture,
                developer: developer, extensions: extensions, little: little, chrome: chrome)
        ) {
            situation.current
        }
        features = WindowFeatures(
            undo: undo, layout: layout, commands: commands, profiles: StoreProfileQueries(app: app), spaces: spaces,
            commandBar: commandBar, navigation: navigation, find: find, switcherCards: switcherHost, peek: peek,
            little: little, permissionPrompt: PermissionPrompt(requests: app.features.requests.permissions),
            extensions: extensions, developer: developer,
            previews: SidebarPreviewsController(accounts: app.features.accounts), capture: capture,
            media: app.features.media, updates: app.features.updates, chrome: pageChrome, panes: paneActions,
            requests: app.features.requests, spacePages: spacePages)
    }

    func attach(_ scope: WindowScope) {
        spaceHost.scope = scope
        spacePages.scope = scope
        tabs.scope = scope
        panes.scope = scope
        outline.scope = scope
        libraryCommands.scope = scope
        chrome.scope = scope
        commandBarHost.scope = scope
        navigationHost.scope = scope
        switcherHost.scope = scope
        peekHost.scope = scope
        littleHost.scope = scope
        extensionsHost.scope = scope
        developerHost.scope = scope
        previewsHost.scope = scope
        captureHost.scope = scope
        pageChrome.scope = scope
        paneActions.scope = scope
        toastHost.scope = scope
        situation.scope = scope
        library?.scope = scope
        features.switcher.host = switcherHost
        features.extensions.host = extensionsHost
        features.developer.host = developerHost
        features.peek.host = peekHost
        features.previews.host = previewsHost
        features.toasts.host = toastHost
        features.capture.host = captureHost
        features.siteSettings.attach(scope)
        features.reloadNudge.attach(scope)
        attachCommandBar(to: scope)
    }

    private func attachCommandBar(to scope: WindowScope) {
        commandBarSource.membership = { [selection = scope.selection] in selection.membership }
        commandBarSource.focused = { [weak scope] in scope?.presentation.focusedContent(of: $0.id) }
        commandBarSource.facts = { [weak scope] content in
            guard let scope else { return CommandBarPageFacts() }
            return CommandBarPageFacts(
                address: scope.links.address(of: content), activeAt: scope.state.local.recency[content]?.latest,
                isVisible: scope.app.windows.all.contains { $0.selection.presented.contains(content) },
                isPresented: scope.selection.presented.contains(content))
        }
        commandBarSource.page = { [weak scope] in
            guard let scope, let url = scope.front.address else { return nil }
            let content = scope.peeks.front == nil ? scope.selection.current : nil
            let tab = content.flatMap(scope.records.tab(holding:))
            let custom = tab.flatMap { $0.isSplit ? nil : $0.customTitle }
            let saved = content.flatMap { scope.records.content($0)?.title }
            let title = custom ?? scope.front.page?.title ?? saved ?? ""
            return CommandBarPage(
                url: url, title: title.isEmpty ? url.host() ?? ReadableAddress.text(url) : title, content: content,
                isCurrent: true)
        }
    }
}
