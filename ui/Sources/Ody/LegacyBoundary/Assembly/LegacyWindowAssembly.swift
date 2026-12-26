import ODK
import OdyApplication

@MainActor
final class LegacyWindowAssembly {
    let features: WindowFeatures
    private let spaceHost = LegacySpaceHost()
    private let handlers: LegacyCommandHandlers
    private let commandBarSource: LegacyCommandBarSource
    private let commandBarHost = LegacyCommandBarHost()
    private weak var model: WindowModel?

    init(store: SidebarStore, engine: any BrowserApplication) {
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
        let handlers = LegacyCommandHandlers(engine: engine, layout: layout)
        self.handlers = handlers
        let situation = LegacyWindowSituation()
        let commands = WindowCommands(handlers: handlers.all(spaces: spaceCommands, commandBar: commandBar)) {
            situation.current
        }
        self.situation = situation
        features = WindowFeatures(
            undo: undo, layout: layout, commands: commands,
            profiles: LegacyProfileQueries(store: store, engine: engine), spaces: spaces, commandBar: commandBar)
    }

    private let situation: LegacyWindowSituation

    func attach(_ model: WindowModel) {
        spaceHost.model = model
        commandBarSource.model = model
        commandBarHost.model = model
        handlers.attach(model)
        situation.model = model
    }
}
