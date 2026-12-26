import OdyApplication
import OdyDomain

extension SpaceEditorController {
    func theme(of space: SidebarSpace) -> WindowTheme { theme(of: SpaceID(space.id)) }

    func customTheme(of space: SidebarSpace) -> WindowTheme? { customTheme(of: SpaceID(space.id)) }
}
