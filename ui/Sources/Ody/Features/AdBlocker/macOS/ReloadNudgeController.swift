import Foundation
import ODK
import Observation
import OdyAdBlocker
import OdyApplication
import OdyIdentity

@MainActor
@Observable
final class ReloadNudgeController {
    private(set) var name: String?
    @ObservationIgnored var blocking: SiteBlockingSwitch?
    @ObservationIgnored var frontPage: () -> (any Page)? = { nil }
    @ObservationIgnored private var nudge = ReloadNudge()

    func reloaded(_ id: PageID) {
        guard let blocker = blocking?.blocker, blocker.isEnabled, let page = frontPage(), page.id == id.rawValue,
            let url = page.url, ["http", "https"].contains(url.scheme ?? ""), let host = url.host()?.lowercased(),
            ReloadNudge.watches(host), !blocker.isExcluded(url)
        else { return }
        nudge.reloaded(on: host, at: Date())
        name = nudge.isShown ? AddressLabel.text(url) : nil
    }

    func turnOff() {
        guard name != nil else { return }
        name = nil
        nudge.answered()
        guard let blocking, let page = frontPage(), page.url?.host()?.lowercased() == nudge.host else { return }
        blocking.set(false, on: page)
    }

    func close() {
        if name != nil { nudge.answered() }
        name = nil
    }

    func dismissed() {
        if name != nil { nudge.dismissed() }
        name = nil
    }
}

extension ReloadNudgeController {
    func attach(_ scope: WindowScope) {
        blocking = SiteBlockingSwitch(blocker: scope.app.adBlocker, requests: scope.app.features.requests)
        frontPage = { [weak scope] in
            guard let chrome = scope?.features.chrome, !chrome.hasPeek else { return nil }
            return chrome.frontPage
        }
    }
}
