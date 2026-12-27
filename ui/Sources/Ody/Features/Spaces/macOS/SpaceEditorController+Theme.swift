import OdyApplication
import OdyDomain
import OdyIdentity

extension SpaceEditorController {
    func theme(of space: SpaceID) -> WindowTheme { customTheme(of: space) ?? .default }
}
