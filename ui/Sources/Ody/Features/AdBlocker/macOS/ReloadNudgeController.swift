import Foundation
import ODK
import Observation
import OdyAdBlocker
import OdyApplication
import OdyIdentity

@MainActor
@Observable
final class ReloadNudgeController {
    enum Popover: Equatable {
        case nudge(String)
        case followUp(String)
    }

    private(set) var popover: Popover?
    @ObservationIgnored var blocking: SiteBlockingSwitch?
    @ObservationIgnored var frontPage: () -> (any Page)? = { nil }
    @ObservationIgnored private var nudge = ReloadNudge()
    @ObservationIgnored private var followUp: (page: UUID, url: URL, name: String)?

    func reloaded(_ id: PageID) {
        guard let blocker = blocking?.blocker, blocker.isEnabled, let page = frontPage(), page.id == id.rawValue,
            let url = page.url, ["http", "https"].contains(url.scheme ?? ""), let host = url.host()?.lowercased(),
            ReloadNudge.watches(host), !blocker.isExcluded(url)
        else { return }
        nudge.reloaded(on: host, at: Date())
        if nudge.isShown {
            popover = .nudge(AddressLabel.text(url))
        } else if case .nudge = popover {
            popover = nil
        }
    }

    func turnOff() {
        guard case .nudge(let name) = popover else { return }
        popover = nil
        nudge.answered()
        guard let blocking, let page = frontPage(), let url = page.url, url.host()?.lowercased() == nudge.host
        else { return }
        followUp = (page.id, url, name)
        blocking.set(false, on: page) { [weak self] in self?.followUp = nil }
        PageLoadEnd.follow(page) { [weak self, followed = FollowedPage(page)] in
            if let page = followed.page { self?.loadEnded(page) }
        }
    }

    func close() {
        if case .nudge = popover { nudge.answered() }
        popover = nil
    }

    func dismissed() {
        if case .nudge = popover { nudge.dismissed() }
        popover = nil
    }

    private func loadEnded(_ page: any Page) {
        guard let followUp, followUp.page == page.id else { return }
        self.followUp = nil
        guard page.navigationResult != .failed, SiteBlockingFollowUp.matches(page.url, followUp.url),
            frontPage()?.id == page.id
        else { return }
        popover = .followUp(followUp.name)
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
