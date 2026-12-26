import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class AccountPreviews {
    typealias OutlookSignIn = (target: any OutlookSignInTarget, request: OutlookAuthorization)

    let preferences = PreviewPreferences()
    var outlookSignIns = SignInFlows<OutlookSignIn>()
    private var gmail = ProfileScoped<GmailAccount, GmailInbox>()
    private var outlookMail = ProfileScoped<OutlookMailbox, OutlookInbox>()
    private var outlookCalendars = ProfileScoped<OutlookMailbox, OutlookCalendar>()
    private var calendars: [UUID: GoogleCalendarSchedule] = [:]
    private let outlookCredentials: OutlookCredentials
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
        outlookCredentials = OutlookCredentials(directory: directory)
    }

    var counts: [String: Int] {
        [
            "gmail": gmail.count, "outlookMail": outlookMail.count, "outlookCalendars": outlookCalendars.count,
            "calendars": calendars.count, "outlookSignIns": outlookSignIns.count,
        ]
    }

    func gmailInbox(for account: GmailAccount, profile: UUID) -> GmailInbox {
        gmail.value(for: account, in: ProfileID(profile)) { GmailInbox(account: account) }
    }

    func knownGmailInbox(for account: GmailAccount, profile: UUID) -> GmailInbox? {
        gmail.value(for: account, in: ProfileID(profile))
    }

    func outlookInbox(for mailbox: OutlookMailbox, profile: UUID) -> OutlookInbox {
        outlookMail.value(for: mailbox, in: ProfileID(profile)) {
            OutlookInbox(mailbox: mailbox, profile: profile, credentials: outlookCredentials)
        }
    }

    func outlookCalendar(for mailbox: OutlookMailbox, profile: UUID) -> OutlookCalendar {
        outlookCalendars.value(for: mailbox, in: ProfileID(profile)) {
            OutlookCalendar(mailbox: mailbox, profile: profile, credentials: outlookCredentials)
        }
    }

    func calendar(for profile: UUID) -> GoogleCalendarSchedule {
        if let existing = calendars[profile] { return existing }
        let schedule = GoogleCalendarSchedule(directory: directory, profile: profile)
        calendars[profile] = schedule
        return schedule
    }

    func tabsChanged(profileOf tab: (UUID) -> UUID?) {
        _ = outlookSignIns.prune { tab($0.rawValue).map(ProfileID.init) }
    }

    func profileRemoved(_ id: UUID) {
        let profile = ProfileID(id)
        gmail.remove(profile).forEach { $0.cancel() }
        outlookMail.remove(profile).forEach { $0.cancel() }
        outlookCalendars.remove(profile).forEach { $0.cancel() }
        outlookCredentials.removeProfile(id)
        calendars.removeValue(forKey: id)?.forget()
        do {
            try GoogleCalendarCredentials(directory: directory, profile: id).remove()
        } catch {
            NSLog("Ody could not remove the deleted profile’s Google Calendar credentials.")
        }
    }
}
