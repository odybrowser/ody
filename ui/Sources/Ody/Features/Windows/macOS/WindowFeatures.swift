import OdyApplication

@MainActor
final class WindowFeatures {
    let undo: DeferredUndo
    let layout: WindowLayoutActions
    let commands: WindowCommands
    let profiles: any ProfileQueries
    let spaces: SpaceEditorController
    let commandBar: CommandBarController

    init(
        undo: DeferredUndo, layout: WindowLayoutActions, commands: WindowCommands, profiles: any ProfileQueries,
        spaces: SpaceEditorController, commandBar: CommandBarController
    ) {
        self.undo = undo
        self.layout = layout
        self.commands = commands
        self.profiles = profiles
        self.spaces = spaces
        self.commandBar = commandBar
    }
}
