import OdyApplication

@MainActor
final class WindowFeatures {
    let undo: DeferredUndo
    let layout: WindowLayoutActions
    let commands: WindowCommands
    let profiles: any ProfileQueries
    let spaces: SpaceEditorController

    init(
        undo: DeferredUndo, layout: WindowLayoutActions, commands: WindowCommands, profiles: any ProfileQueries,
        spaces: SpaceEditorController
    ) {
        self.undo = undo
        self.layout = layout
        self.commands = commands
        self.profiles = profiles
        self.spaces = spaces
    }
}
