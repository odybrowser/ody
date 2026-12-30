import Foundation
import ODK
import OdyAdBlocker
import OdyAnalytics
import OdyApplication
import OdyIdentity

@MainActor
final class SiteSettingsController {
    struct Subject {
        let page: any Page
        let context: any BrowserContext
        let id: ContextID
    }

    var subject: () -> Subject? = { nil }
    var showDetails: () -> Void = {}
    var blocking: SiteBlockingSwitch?
    var previews: () -> PreviewPreferences? = { nil }
    var keptSites: KeptSites?
    var noted: (UsageSignal) -> Void = { _ in }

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

    var keptSite: KeptSiteSwitch? {
        guard let keptSites, let subject = subject(), let url = subject.page.url, KeptHosts.host(of: url) != nil
        else { return nil }
        return KeptSiteSwitch(sites: keptSites, context: subject.id, url: url)
    }

    func toggleBlocking(on page: any Page) {
        guard let blocking, let url = page.url else { return }
        noted(.feature(.adBlocker))
        blocking.set(blocking.blocker.isExcluded(url), on: page)
    }
}
