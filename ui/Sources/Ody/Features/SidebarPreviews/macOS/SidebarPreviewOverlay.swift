import SwiftUI

struct SidebarPreviewOverlay: View {
    let previews: SidebarPreviewsController
    let layout: WindowLayoutController
    let tab: UUID
    let anchor: CGRect

    var body: some View {
        if let calendar = previews.calendarPreview(for: tab) {
            CalendarPreviewView(
                previews: previews, layout: layout, tabID: tab, schedule: calendar.schedule, site: calendar.site,
                anchor: anchor
            )
            .id(tab)
        } else if let schedule = previews.outlookCalendar(for: tab) {
            CalendarPreviewView(previews: previews, layout: layout, tabID: tab, schedule: schedule, anchor: anchor)
                .id(tab)
        } else if let inbox = previews.gmailInbox(for: tab) {
            MailPreviewView(
                layout: layout, tabID: tab, isFavorite: previews.isFavorite(tab), state: inbox.state,
                compose: inbox.account.compose, navigate: { previews.openGmail($0, from: tab, inbox: inbox) },
                anchor: anchor
            )
            .task(id: ObjectIdentifier(inbox)) { await previews.refreshGmail(inbox, from: tab) }
            .id(tab)
        } else if let inbox = previews.outlookInbox(for: tab) {
            MailPreviewView(
                layout: layout, tabID: tab, isFavorite: previews.isFavorite(tab), state: inbox.state,
                compose: OutlookMailbox.compose, navigate: { previews.openOutlook($0, from: tab, inbox: inbox) },
                connect: { previews.signInToOutlook(from: tab, target: inbox) },
                disconnect: inbox.connected ? { inbox.disconnect() } : nil, anchor: anchor
            )
            .task(id: ObjectIdentifier(inbox)) { await inbox.refresh() }
            .id(tab)
        } else if let site = previews.recentPagesSite(for: tab) {
            RecentPagesPreviewView(previews: previews, layout: layout, tabID: tab, site: site, anchor: anchor)
                .id(tab)
        }
    }
}
