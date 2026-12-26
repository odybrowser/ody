import OdyApplication
import OdyDomain

extension SpaceMenu {
    init(
        model: WindowModel, space: SidebarSpace, inLibrary: Bool = false, changeIcon: @escaping () -> Void,
        rename: @escaping () -> Void, editTheme: @escaping () -> Void
    ) {
        self.init(
            commands: model.features.commands, spaces: model.features.spaces, profiles: model.features.profiles,
            space: SpaceEntry(space, isShared: model.state.isGlobal(space.id)), inLibrary: inLibrary,
            changeIcon: changeIcon, rename: rename, editTheme: editTheme)
    }

    init(model: WindowModel, layout: WindowLayoutController, space: SidebarSpace) {
        let id = SpaceID(space.id)
        let commands = model.features.commands
        self.init(model: model, space: space) {
            model.selectSpace(space.id)
            layout.iconPickerSpaceID = space.id
        } rename: {
            commands.perform(.spaces(.renameSpace(id)))
        } editTheme: {
            commands.perform(.spaces(.editThemeOf(id)))
        }
    }
}
