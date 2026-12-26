import Foundation

extension SidebarPreviewsController {
    func calendarPreview(for tab: UUID) -> (site: CalendarPreviewSite, schedule: GoogleCalendarSchedule)? {
        guard let site = CalendarPreviewSite(url: host?.previewableAddress(of: tab)),
            site == .google ? preferences.calendarEnabled : preferences.notionCalendar,
            let profile = host?.shownProfile
        else { return nil }
        let schedule = accounts.calendar(for: profile)
        return schedule.api == nil ? nil : (site, schedule)
    }

    func connectCalendar(from tab: UUID, email: String? = nil) {
        guard let host, let schedule = calendarPreview(for: tab)?.schedule, let space = host.selectedSpace,
            let profile = host.shownProfile
        else { return }
        var signIn: UUID?
        schedule.connect(email: email) { [weak self, weak host] url in
            guard let self, let host, host.selectedSpace == space, calendarPreview(for: tab)?.schedule === schedule
            else { return false }
            let previous = host.selectedTab
            host.openInNewTab(url)
            guard let created = host.selectedTab else { return false }
            signIn = created
            calendarSignIns[created] = (schedule, previous, profile)
            return true
        } finished: { [weak self] in
            if let signIn { self?.finishCalendarSignIn(signIn) }
        }
    }

    func cancelCalendarSignIn(in tab: UUID) -> Bool {
        guard let signIn = calendarSignIns[tab] else { return false }
        signIn.schedule.cancelConnection()
        finishCalendarSignIn(tab)
        return true
    }

    func finishCalendarSignIn(_ tab: UUID) {
        guard let signIn = calendarSignIns.removeValue(forKey: tab) else { return }
        host?.closeCalendarSignIn(tab, returningTo: signIn.previous)
    }

    func openCalendar(_ url: URL, from tab: UUID, schedule: GoogleCalendarSchedule, join: Bool = false) {
        guard let host, let preview = calendarPreview(for: tab), preview.schedule === schedule else { return }
        if join {
            guard schedule.orderedEvents.contains(where: { $0.call == url && $0.canAttend }) else { return }
            host.openInNewTab(url)
        } else if url == preview.site.editor || schedule.orderedEvents.contains(where: { $0.permalink == url }) {
            host.open(url == preview.site.editor ? url : preview.site.eventURL(for: url), in: tab)
        }
    }
}
