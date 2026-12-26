import Foundation
import ODK
import OdyDomain

@MainActor
final class LegacyExtensionsHost: ExtensionsHost {
    weak var model: WindowModel?
    private let engine: any BrowserApplication

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    var shownProfile: ProfileID? { (model?.profileID).map(ProfileID.init) }
    var heldProfiles: [ProfileID] { model?.browsers.keys.map(ProfileID.init) ?? [] }
    var canShowPicker: Bool { model?.canShowSiteControls ?? false }

    func browser(of profile: ProfileID) -> (any Browser)? { model?.browsers[profile.rawValue] }

    func installed(in profile: ProfileID) -> [BrowserExtension] {
        engine.browserContext(id: profile.rawValue).extensions.items
    }

    func open(_ url: URL) { model?.newTab(url) }

    func installFormatter(forDeveloperModeOn content: ContentID) {
        model?.enteredDeveloperMode(for: content.rawValue)
    }
}
