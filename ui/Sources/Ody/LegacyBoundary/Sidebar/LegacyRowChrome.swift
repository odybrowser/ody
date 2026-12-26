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
        return AnyView(TabFavicon(model: model, tab: tab))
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
        return AnyView(SplitViewCountBadge(model: model, count: count))
    }

    func tabMenu(for content: ContentID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return NSMenu() }
        return TabContextMenu(model: model, tab: tab, changeIcon: changeIcon, rename: rename).make()
    }

    func folderMenu(for folder: FolderID, changeIcon: @escaping () -> Void, rename: @escaping () -> Void) -> NSMenu {
        guard let model, let record = model.state.tree.folder(folder.rawValue) else { return NSMenu() }
        return FolderContextMenu(model: model, folder: record, changeIcon: changeIcon, rename: rename).make()
    }

    func previews(_ content: ContentID, eligible: Bool) -> Bool {
        guard let model, model.sidebarContext == .global, let tab = model.state.tree.tab(content.rawValue) else {
            return false
        }
        let preferences = model.previewPreferences
        if CalendarPreviewSite(url: tab.url) != nil { return eligible && model.calendarPreview(for: tab.id) != nil }
        if OutlookMailbox(url: tab.url, service: .calendar) != nil { return preferences.outlookCalendar }
        if OutlookMailbox(url: tab.url) != nil { return preferences.outlookMail }
        if GmailAccount(url: tab.url) != nil { return preferences.gmailEnabled }
        return RecentPagesSite(url: tab.url).map(preferences.isEnabled) ?? false
    }

    func combinedCount(_ members: [UUID], onto content: ContentID) -> Int {
        model?.combinedTabIDs(members, onto: content.rawValue).count ?? 0
    }

    func grab(_ grab: SidebarRowGrab, with drag: SidebarDrag?, layout: WindowLayoutController) {
        guard let model, let entry = entry(of: grab.item) else { return }
        let section: SidebarDrag.Section =
            grab.isFavorite ? .favorites : grab.item.folder != nil || grab.isPinned ? .pinned : .today
        drag?.update(
            entry, from: section, glyph: grab.glyph, at: grab.location, start: grab.start,
            previous: grab.previous?.rawValue, members: grab.members.map(LegacySidebarCommands.id), model: model,
            layout: layout)
    }

    func drop(with drag: SidebarDrag?, layout: WindowLayoutController) {
        guard let model else { return }
        drag?.finish(model: model, layout: layout)
    }

    private func entry(of item: ItemID) -> SidebarEntry? {
        guard let state = model?.state else { return nil }
        switch item {
        case .folder(let folder): return state.tree.folder(folder.rawValue).map(SidebarEntry.folder)
        case .tab(let tab):
            guard state.splitView(tab.rawValue) != nil else {
                return state.tree.tab(tab.rawValue).map(SidebarEntry.tab)
            }
            let tabs = (state.tree[tab.rawValue]?.childIDs ?? []).compactMap(state.tree.tab)
            return .splitView(id: tab.rawValue, tabs: tabs)
        }
    }
}
