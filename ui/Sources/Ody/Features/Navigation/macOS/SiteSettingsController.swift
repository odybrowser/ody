import Foundation
import ODK
import OdyApplication

@MainActor
final class SiteSettingsController {
    struct Subject {
        let page: any Page
        let context: any BrowserContext
    }

    var subject: () -> Subject? = { nil }
    var showDetails: () -> Void = {}
    var adBlocker: AdBlocker?
    var previews: () -> PreviewPreferences? = { nil }

    var isAvailable: Bool { ["http", "https", "chrome"].contains(subject()?.page.url?.scheme) }

    var settings: [SiteSetting] {
        guard let subject = subject(), subject.page.securityLevel == .secure, let url = subject.page.url else {
            return []
        }
        let changed = subject.context.changedSiteSettings(for: url) ?? []
        let pictureInPicture = changed.first { $0.type == .automaticPictureInPicture }?.value
        return changed.filter { $0.type != .automaticPictureInPicture }
            + [SiteSetting(type: .automaticPictureInPicture, value: pictureInPicture == .block ? .block : .allow)]
    }

    func toggle(_ setting: SiteSetting) {
        guard let subject = subject(), let url = subject.page.url else { return }
        subject.context.setSiteSetting(setting.type, to: setting.value.isAllowed ? .block : .allow, for: url)
    }
}
