import OdyApplication
import OdyDomain

extension SpaceEditorController {
    func theme(of space: SpaceID) -> WindowTheme { customTheme(of: space) ?? .default }
}
