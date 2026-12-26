import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
protocol SidebarPreviewsHost: AnyObject {
    var shownProfile: UUID? { get }
    var selectedSpace: UUID? { get }
    var selectedTab: UUID? { get }
    func previewableAddress(of tab: UUID) -> URL?
    func isFavorite(_ tab: UUID) -> Bool
    func open(_ url: URL, in tab: UUID)
    func openInNewTab(_ url: URL)
    func openSignInTab(holding url: URL, from opener: UUID) -> UUID
    func show(_ tab: UUID)
    func closeCalendarSignIn(_ tab: UUID, returningTo previous: UUID?)
    func closeOutlookSignIn(_ tab: UUID)
    func context(for profile: UUID) -> any BrowserContext
    func explain(_ title: String, _ text: String)
}

@MainActor
final class SidebarPreviewsController {
    let accounts: AccountPreviews
    weak var host: (any SidebarPreviewsHost)?
    var calendarSignIns: [UUID: (schedule: GoogleCalendarSchedule, previous: UUID?, profile: UUID)] = [:]

    init(accounts: AccountPreviews) { self.accounts = accounts }

    var preferences: PreviewPreferences { accounts.preferences }

    func isFavorite(_ tab: UUID) -> Bool { host?.isFavorite(tab) ?? false }

    func recentPagesSite(for tab: UUID) -> RecentPagesSite? {
        guard let site = RecentPagesSite(url: host?.previewableAddress(of: tab)), preferences.isEnabled(site) else {
            return nil
        }
        return site
    }

    func recentPages(for site: RecentPagesSite, tab: UUID) async -> [RecentPage] {
        guard let host, recentPagesSite(for: tab) == site, let profile = host.shownProfile else { return [] }
        let entries = await host.context(for: profile).history(
            matching: site == .linear ? "linear.app/" : site.rawValue, maxResults: 100)
        guard !Task.isCancelled, host.shownProfile == profile, recentPagesSite(for: tab) == site else { return [] }
        return site.documents(in: entries)
    }

    func openRecentPage(_ url: URL, from tab: UUID) {
        guard let host, let site = recentPagesSite(for: tab), RecentPagesSite(url: url) == site else { return }
        if site == .linear { host.open(url, in: tab) } else { host.openInNewTab(url) }
    }

    func windowClosing() {
        for (tab, signIn) in calendarSignIns {
            signIn.schedule.cancelConnection()
            finishCalendarSignIn(tab)
        }
    }

    func reconcile(profileOf: (UUID) -> UUID?) {
        for (tab, signIn) in calendarSignIns where profileOf(tab) != signIn.profile {
            calendarSignIns.removeValue(forKey: tab)
            signIn.schedule.cancelConnection()
        }
    }
}
