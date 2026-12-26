import AppKit
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
final class LegacySwitcherHost: SwitcherHost, SwitcherCards {
    weak var model: WindowModel?
    private var kept: [UUID: NSImage] = [:]

    var recentItems: [ContentID] { model?.recentTabIDs.map { ContentID($0) } ?? [] }
    var current: ContentID? { model?.selectedTabID.map { ContentID($0) } }
    var theme: WindowTheme { model.flatMap { model in model.space.map(model.features.spaces.theme(of:)) } ?? .default }
    var nextShortcut: ARCKeyboardShortcut? { model?.keyBindings.state.shortcut(for: SwitcherShortcut.next) }
    var previousShortcut: ARCKeyboardShortcut? { model?.keyBindings.state.shortcut(for: SwitcherShortcut.previous) }

    func switcherWillOpen() {
        guard let model else { return }
        model.features.commandBar.close()
        guard model.features.switcher.switcher == nil, !model.recentTabIDs.isEmpty else { return }
        model.presentedPages.forEach { $0.requestThumbnail() }
        model.peek?.requestThumbnail()
    }

    func switcherEnded() {
        kept = [:]
    }

    func show(_ content: ContentID) {
        model?.show(content.rawValue)
    }

    func closeFromSwitcher(_ content: ContentID) {
        guard let model else { return }
        let tabID = content.rawValue
        if model.keepsRowWhenClosedFromSwitcher(tabID) {
            kept[tabID] = model.state.tree.tab(tabID).flatMap(picture(of:))
        }
        model.closeSwitcherItem(tabID)
    }

    func card(for content: ContentID) -> SwitcherCard? {
        guard let model, let tab = model.state.tree.tab(content.rawValue) else { return nil }
        let state = model.state
        let panes = state.presentedTabIDs(with: tab.id).compactMap { state.tree.tab($0) }
        let peek = model.peeks[tab.id]
        return SwitcherCard(
            title: model.title(for: tab),
            panes: (panes.count > 1 ? panes : [tab]).map { pane in
                SwitcherCard.Pane(
                    id: ContentID(pane.id), picture: picture(of: pane),
                    icon: AnyView(TabFavicon(model: model, tab: pane)))
            },
            isVertical: state.splitViewID(containing: tab.id).flatMap(state.splitView)?.layoutOrientation == .vertical,
            peek: peek.map { SwitcherCard.Peek(picture: model.contentSnapshot(of: $0), icon: $0.favicon) })
    }

    private func picture(of tab: SidebarTab) -> NSImage? {
        model?.livePage(for: tab.id).flatMap { model?.contentSnapshot(of: $0) } ?? kept[tab.id]
    }
}
