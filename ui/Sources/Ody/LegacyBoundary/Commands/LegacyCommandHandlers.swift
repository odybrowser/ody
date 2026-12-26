import ODK
import OdyApplication

@MainActor
final class LegacyCommandHandlers {
    private let navigation = LegacyNavigationCommands()
    private let find = LegacyFindCommands()
    private let commandBar = LegacyCommandBarCommands()
    private let tabs = LegacyTabCommands()
    private let panes = LegacyPaneCommands()
    private let outline = LegacyOutlineCommands()
    private let library = LegacyLibraryCommands()
    private let peek = LegacyPeekCommands()
    private let capture = LegacyCaptureCommands()
    private let developer: LegacyDeveloperCommands
    private let extensions = LegacyExtensionCommands()
    private let little = LegacyLittleCommands()
    private let chrome = LegacyChromeCommands()

    init(engine: any BrowserApplication, layout: WindowLayoutActions) {
        developer = LegacyDeveloperCommands(engine: engine)
        tabs.revealCurrentTab = { [layout] in layout.revealCurrentTab() }
        outline.revealCurrentTab = { [layout] in layout.revealCurrentTab() }
        outline.toggleSidebar = { [layout] in layout.toggleSidebar() }
    }

    func all(spaces: SpaceCommands) -> WindowCommandHandlers {
        WindowCommandHandlers(
            navigation: navigation, find: find, commandBar: commandBar, tabs: tabs, panes: panes, outline: outline,
            spaces: spaces, library: library, peek: peek, capture: capture, developer: developer,
            extensions: extensions, little: little, chrome: chrome)
    }

    func attach(_ model: WindowModel) {
        navigation.model = model
        find.model = model
        commandBar.model = model
        tabs.model = model
        panes.model = model
        outline.model = model
        library.model = model
        peek.model = model
        capture.model = model
        developer.model = model
        extensions.model = model
        little.model = model
        chrome.model = model
    }
}

@MainActor
final class LegacyWindowSituation {
    weak var model: WindowModel?

    var current: WindowSituation {
        guard let model else { return WindowSituation(surface: .regular, isAnswering: false, isCreatingSpace: false) }
        let surface: WindowSituation.Surface =
            switch model.sidebarContext {
            case .global: .regular
            case .incognito: .incognito
            case .standalone: .standalone
            case nil: .little
            }
        return WindowSituation(
            surface: model.isLittle ? .little : surface,
            isAnswering: model.dialog != nil || model.extensionRequest != nil,
            isCreatingSpace: model.features.spaces.creation != nil)
    }
}
