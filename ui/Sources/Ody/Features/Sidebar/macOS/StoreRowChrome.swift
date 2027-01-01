import AppKit
import OdyDomain
import OdyIdentity
import SwiftUI

@MainActor
final class StoreRowChrome: SidebarRowChrome {
    private weak var scope: WindowScope?

    init(scope: WindowScope) {
        self.scope = scope
    }

    var archiveShortcut: ARCKeyboardShortcut? { scope?.app.keyBindings.state.shortcut(for: "archiveTab") }

    private func icon(of content: ContentID) -> String? {
        guard let tab = scope?.records.tab(holding: content) else { return nil }
        return tab.isSplit ? nil : tab.icon
    }

    func favicon(of content: ContentID) -> AnyView {
        guard let scope, scope.records.content(content) != nil else { return AnyView(EmptyView()) }
        return AnyView(TabFavicon(icon: icon(of: content), favicon: scope.rows.favicon(of: content)))
    }

    func tileImage(of content: ContentID) -> NSImage? {
        icon(of: content).map(TabIconImage.image(for:)) ?? scope?.rows.favicon(of: content)
    }

    func siteImage(of content: ContentID) -> NSImage? { scope?.rows.favicon(of: content) }

    func peekFavicon(of content: ContentID) -> NSImage? { scope?.peeks.page(over: content)?.favicon }

    func unreadBadge(of content: ContentID, shown: Bool) -> AnyView {
        guard let scope else { return AnyView(EmptyView()) }
        return AnyView(StoreUnreadBadge(scope: scope, content: content, isShown: shown))
    }

    func splitBadge(count: Int) -> AnyView {
        guard let scope else { return AnyView(EmptyView()) }
        return AnyView(SplitViewCountBadge(theme: scope.theme, count: count))
    }

    func tabMenu(for content: ContentID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu {
        guard let scope, scope.records.content(content) != nil else { return NSMenu() }
        return StoreTabMenu(scope: scope, content: content, changeIcon: changeIcon, rename: rename).make()
    }

    func managedFolderOptions(for folder: FolderID) -> NSMenu? {
        scope.flatMap { scope in
            StoreLiveFolderMenu(folders: scope.app.liveFolders, folder: folder) { [weak scope] in
                scope?.folders.editFeed(of: folder)
            }
            .make()
        }
    }

    func previews(_ content: ContentID, eligible: Bool) -> Bool {
        guard let scope, scope.kind == .regular, let url = scope.records.content(content)?.address else {
            return false
        }
        let preferences = scope.app.features.accounts.preferences
        if CalendarPreviewSite(url: url) != nil {
            return eligible && scope.features.previews.calendarPreview(for: content.rawValue) != nil
        }
        if OutlookMailbox(url: url, service: .calendar) != nil { return preferences.outlookCalendar }
        if OutlookMailbox(url: url) != nil { return preferences.outlookMail }
        if GmailAccount(url: url) != nil { return preferences.gmailEnabled }
        return RecentPagesSite(url: url).map(preferences.isEnabled) ?? false
    }
}

struct StoreUnreadBadge: View {
    let scope: WindowScope
    let content: ContentID
    let isShown: Bool

    var body: some View {
        let previews = scope.features.previews
        let gmail = isShown ? previews.gmailInbox(for: content.rawValue) : nil
        Color.clear
            .overlay(alignment: .bottomTrailing) {
                if gmail?.hasUnread(since: scope.records.tab(holding: content)?.viewedAt) == true {
                    Circle().fill(Color(red: 0.918, green: 0.263, blue: 0.208))
                        .frame(width: 7, height: 7)
                        .padding(6)
                        .accessibilityLabel("Unread Gmail")
                }
            }
            .task(id: gmail.map(ObjectIdentifier.init)) {
                guard let gmail else { return }
                while !Task.isCancelled {
                    await previews.refreshGmail(gmail, from: content.rawValue)
                    try? await Task.sleep(for: .seconds(60))
                }
            }
            .allowsHitTesting(false)
    }
}
