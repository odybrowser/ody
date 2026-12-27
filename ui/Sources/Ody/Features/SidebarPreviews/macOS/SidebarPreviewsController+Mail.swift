import Foundation
import OdyIdentity

extension SidebarPreviewsController {
    func gmailInbox(for tab: UUID) -> GmailInbox? {
        guard preferences.gmailEnabled, let account = GmailAccount(url: host?.previewableAddress(of: tab)),
            let profile = host?.shownProfile
        else { return nil }
        return accounts.gmailInbox(for: account, profile: profile)
    }

    func refreshGmail(_ inbox: GmailInbox, from tab: UUID) async {
        guard let host, gmailInbox(for: tab) === inbox, let profile = host.shownProfile else { return }
        await inbox.refresh(in: host.context(for: profile))
    }

    func openGmail(_ url: URL, from tab: UUID, inbox: GmailInbox) {
        guard gmailInbox(for: tab) === inbox, inbox.account.messageURL(url.absoluteString) != nil else { return }
        host?.open(url, in: tab)
    }

    private func outlookMailbox(for tab: UUID, service: OutlookService) -> OutlookMailbox? {
        guard service == .mail ? preferences.outlookMail : preferences.outlookCalendar else { return nil }
        return OutlookMailbox(url: host?.previewableAddress(of: tab), service: service)
    }

    func outlookInbox(for tab: UUID) -> OutlookInbox? {
        guard let mailbox = outlookMailbox(for: tab, service: .mail), let profile = host?.shownProfile else {
            return nil
        }
        return accounts.outlookInbox(for: mailbox, profile: profile)
    }

    func outlookCalendar(for tab: UUID) -> OutlookCalendar? {
        guard let mailbox = outlookMailbox(for: tab, service: .calendar), let profile = host?.shownProfile else {
            return nil
        }
        return accounts.outlookCalendar(for: mailbox, profile: profile)
    }

    func openOutlook(_ url: URL, from tab: UUID, inbox: OutlookInbox) {
        guard outlookInbox(for: tab) === inbox, inbox.mailbox.allows(url) else { return }
        host?.open(url, in: tab)
    }

    func openCalendar(_ url: URL, from tab: UUID, schedule: OutlookCalendar, join: Bool = false) {
        guard let host, outlookCalendar(for: tab) === schedule else { return }
        if join {
            guard case .loaded(let events) = schedule.state, events.contains(where: { $0.canAttend && $0.call == url })
            else { return }
            host.openInNewTab(url)
        } else if schedule.mailbox.allows(url) {
            host.open(url, in: tab)
        }
    }

    func signInToOutlook(from tab: UUID, target: any OutlookSignInTarget) {
        guard let host, outlookMailbox(for: tab, service: target.service) == target.mailbox,
            host.shownProfile == target.profile
        else { return }
        if let existing = accounts.outlookSignIns.tab(of: ObjectIdentifier(target)) {
            return host.show(existing.rawValue)
        }
        guard let request = OutlookAuthorization(mailbox: target.mailbox, service: target.service) else {
            return host.explain(
                "Outlook sign-in is unavailable",
                "This copy of Ody needs a Microsoft application ID to connect to Outlook.")
        }
        let created = host.openSignInTab(holding: request.url, from: tab)
        accounts.outlookSignIns.begin(
            (target, request), in: TabID(created), for: ObjectIdentifier(target), profile: ProfileID(target.profile))
    }

    func signInPageSettled(_ tab: UUID, at url: URL?) -> Bool {
        guard let flow = accounts.outlookSignIns.flow(in: TabID(tab)) else { return false }
        guard let url, OutlookAuthorization.isCallback(url) else { return true }
        flow.target.finishSignIn(flow.request, callback: url)
        host?.closeOutlookSignIn(tab)
        return true
    }
}
