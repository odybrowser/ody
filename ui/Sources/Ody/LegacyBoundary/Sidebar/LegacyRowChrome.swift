import AppKit
import OdyDomain
import SwiftUI

@MainActor
final class LegacyRowChrome: SidebarRowChrome {
    private weak var model: WindowModel?

    init(model: WindowModel) {
        self.model = model
    }

    var archiveShortcut: ARCKeyboardShortcut? { model?.keyBindings.state.shortcut(for: "archiveTab") }

    func favicon(of content: ContentID) -> AnyView {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return AnyView(EmptyView()) }
        return AnyView(TabFavicon(icon: tab.icon, favicon: model.favicon(for: tab)))
    }

    func tileImage(of content: ContentID) -> NSImage? {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return nil }
        return tab.icon.map(TabIconImage.image(for:)) ?? model.favicon(for: tab)
    }

    func siteImage(of content: ContentID) -> NSImage? {
        guard let model else { return nil }
        return model.state.tree.tab(content.rawValue).flatMap(model.favicon)
    }

    func peekFavicon(of content: ContentID) -> NSImage? { model?.peeks[content.rawValue]?.favicon }

    func unreadBadge(of content: ContentID, shown: Bool) -> AnyView {
        guard let model else { return AnyView(EmptyView()) }
        return AnyView(LegacyUnreadBadge(model: model, tab: content.rawValue, isShown: shown))
    }

    func splitBadge(count: Int) -> AnyView {
        guard let model else { return AnyView(EmptyView()) }
        return AnyView(SplitViewCountBadge(theme: model.theme, count: count))
    }

    func tabMenu(for content: ContentID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return NSMenu() }
        return LegacyTabMenu(model: model, tab: tab, changeIcon: changeIcon, rename: rename).make()
    }

    func managedFolderOptions(for folder: FolderID) -> NSMenu? {
        guard let model, let record = model.state.tree.folder(folder.rawValue) else { return nil }
        return LegacyLiveFolderMenu(model: model, folder: record).make()
    }

    func previews(_ content: ContentID, eligible: Bool) -> Bool {
        guard let model, model.sidebarContext == .global, let tab = model.state.tree.tab(content.rawValue) else {
            return false
        }
        let preferences = model.previewPreferences
        if CalendarPreviewSite(url: tab.url) != nil {
            return eligible && model.features.previews.calendarPreview(for: tab.id) != nil
        }
        if OutlookMailbox(url: tab.url, service: .calendar) != nil { return preferences.outlookCalendar }
        if OutlookMailbox(url: tab.url) != nil { return preferences.outlookMail }
        if GmailAccount(url: tab.url) != nil { return preferences.gmailEnabled }
        return RecentPagesSite(url: tab.url).map(preferences.isEnabled) ?? false
    }
}
