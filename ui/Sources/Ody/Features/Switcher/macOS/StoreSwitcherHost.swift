import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdySwitcher
import SwiftUI

@MainActor
final class StoreSwitcherHost: SwitcherHost, SwitcherCards {
    weak var scope: WindowScope?
    private var kept: [ContentID: NSImage] = [:]

    var recentItems: [ContentID] {
        guard let scope else { return [] }
        let records = scope.records
        let dates = scope.state.local.recency.compactMapValues(\.latest)
        var contents = dates.keys.sorted { dates[$0]! > dates[$1]! }
        if let current = scope.selection.current {
            contents.removeAll { $0 == current }
            contents.insert(current, at: 0)
        }
        let deselected = scope.selection.deselected
        let shown = scope.shownProfile
        var cards = Set<ContentID>()
        return contents.filter { !deselected.contains($0) && records.profile(of: $0) == shown }
            .compactMap { content in
                guard let tab = records.tab(holding: content) else { return nil }
                let card = tab.isSplit ? scope.presentation.focusedContent(of: tab.id) ?? content : content
                return cards.insert(card).inserted ? card : nil
            }
    }

    var current: ContentID? { scope?.selection.current }
    var theme: WindowTheme { scope?.theme ?? .default }
    var nextShortcut: ARCKeyboardShortcut? { scope?.app.keyBindings.state.shortcut(for: SwitcherShortcut.next) }
    var previousShortcut: ARCKeyboardShortcut? {
        scope?.app.keyBindings.state.shortcut(for: SwitcherShortcut.previous)
    }

    func switcherWillOpen() {
        guard let scope else { return }
        scope.features.commandBar.close()
        guard scope.features.switcher.switcher == nil, !recentItems.isEmpty else { return }
        scope.pages.presented.forEach { $0.requestThumbnail() }
        scope.peeks.front?.requestThumbnail()
    }

    func switcherEnded() { kept = [:] }

    func show(_ content: ContentID) {
        guard let scope else { return }
        scope.usage.performing(.shows) { scope.switching.reveal(content) }
    }

    func closeFromSwitcher(_ content: ContentID) {
        guard let scope else { return }
        if scope.closing.keepsRowWhenClosedFromSwitcher(content) { kept[content] = picture(of: content) }
        scope.closing.closeSwitcherItem(content)
    }

    func card(for content: ContentID) -> SwitcherCard? {
        guard let scope, let tab = scope.records.tab(holding: content) else { return nil }
        let panes = scope.records.presented(with: content)
        let peek = scope.peeks.page(over: content)
        return SwitcherCard(
            title: scope.saving.title(of: content),
            panes: (panes.count > 1 ? panes : [content]).map { pane in
                SwitcherCard.Pane(id: pane, picture: picture(of: pane), icon: scope.rowChrome.favicon(of: pane))
            }, isVertical: tab.layout?.orientation == .vertical,
            peek: peek.map { SwitcherCard.Peek(picture: scope.app.snapshots.snapshot(of: $0), icon: $0.favicon) })
    }

    private func picture(of content: ContentID) -> NSImage? {
        guard let scope else { return nil }
        return scope.pages.live(content).flatMap(scope.app.snapshots.snapshot(of:)) ?? kept[content]
    }
}
