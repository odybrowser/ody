import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacyLittleHost: LittleHost {
    weak var model: WindowModel?

    var entryPoint: LittleBrowserEntryPoint? { model?.little?.session.entryPoint }
    var profile: ProfileID? { (model?.little?.profile).map(ProfileID.init) }
    var hasSelection: Bool { model?.selectedTabID != nil }
    var hasFrontPage: Bool { model?.frontPage != nil }

    var tipCount: Int {
        get { UserDefaults.standard.integer(forKey: LittleBrowserPreferences.tipCountKey) }
        set { UserDefaults.standard.set(newValue, forKey: LittleBrowserPreferences.tipCountKey) }
    }

    func destination(for profile: ProfileID) -> SpaceID? {
        model?.littleDestination(profile.rawValue).map(SpaceID.init)
    }

    func name(of space: SpaceID) -> String? { model?.state.space(space.rawValue)?.name }

    func moveSelection(to space: SpaceID) {
        guard let model, let tabID = model.selectedTabID else { return }
        model.moveItems([tabID], toSpace: space.rawValue)
    }
}
