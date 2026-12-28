import Foundation
import ODK
import OdyAdBlocker

@MainActor
final class SiteSettingsController {
    struct Subject {
        let page: any Page
        let context: any BrowserContext
    }

    var subject: () -> Subject? = { nil }
    var showDetails: () -> Void = {}
    var blocking: SiteBlockingSwitch?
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

    var canChangePopups: Bool { ["http", "https"].contains(subject()?.page.url?.scheme) }

    var allowsPopups: Bool {
        guard let subject = subject(), let url = subject.page.url else { return false }
        return subject.context.changedSiteSettings(for: url)?.first { $0.type == .popups }?.value.isAllowed == true
    }

    func allowPopups(_ allowed: Bool) {
        guard canChangePopups, let subject = subject(), let url = subject.page.url else { return }
        subject.context.setSiteSetting(.popups, to: allowed ? .allow : .block, for: url)
    }

    func toggle(_ setting: SiteSetting) {
        guard let subject = subject(), let url = subject.page.url else { return }
        subject.context.setSiteSetting(setting.type, to: setting.value.isAllowed ? .block : .allow, for: url)
    }

    var adBlocker: AdBlocker? { blocking?.blocker }

    func toggleBlocking(on page: any Page) {
        guard let blocking, let url = page.url else { return }
        blocking.set(blocking.blocker.isExcluded(url), on: page)
    }
}
