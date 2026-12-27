import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StoreCommandBarHost: CommandBarHost {
    weak var scope: WindowScope?

    var selection: CommandBarSelection {
        CommandBarSelection(
            space: scope?.selection.shownSpace ?? SpaceID(UUID()), content: scope?.selection.current)
    }

    var shownContext: (any BrowserContext)? {
        guard let scope, let context = scope.front.shownContext else { return nil }
        return scope.app.runtime.engine.context(context)
    }

    func opening(_ destination: CommandBar.Destination) -> CommandBarOpening? {
        guard let scope, destination == .newTab || scope.features.shownDialog == nil else { return nil }
        let edited = destination == .currentTab ? scope.selection.current : nil
        guard let context = edited.flatMap({ scope.records.key(of: $0)?.context }) ?? scope.front.shownContext
        else { return nil }
        return CommandBarOpening(
            destination: edited == nil ? .newTab : .currentTab, context: scope.app.runtime.engine.context(context),
            currentURL: edited == nil ? nil : scope.front.address, usesPicks: scope.kind != .incognito)
    }

    func commands() -> [CommandAction] { scope.map { CommandBarActions.snapshot(for: facts(of: $0)) } ?? [] }

    private func facts(of scope: WindowScope) -> CommandActionFacts {
        let records = scope.records
        let selected = scope.selection.current
        let main = scope.kind == .regular
        let pages = scope.app.windows.all.flatMap { $0.pages.contents.values }
        var facts = CommandActionFacts(
            settingsShortcut: scope.app.keyBindings.state.shortcut(for: "viewPreferences"),
            movesTab: selected != nil, extensions: scope.kind == .incognito ? nil : scope.features.extensions.actions,
            hasSound: pages.contains { $0.isAudible && !$0.isMuted }, hasMuted: pages.contains { $0.isMuted },
            undo: scope.window?.undoManager)
        if main, scope.features.spaces.creation == nil {
            facts.otherSpaces = scope.features.spaces.spaces.filter { $0.id != scope.selection.shownSpace }
        }
        if let selected, scope.kind != .little {
            let saved = records.keepsAddress(selected) ? records.content(selected)?.address : nil
            let live = scope.links.address(of: selected)
            facts.tab = CommandActionFacts.Tab(
                canReset: saved != nil && live != nil && live != saved,
                isFavorite: main ? records.isFavorite(selected) : nil)
        }
        if scope.selection.presented.count > 1, let tab = selected.flatMap(records.tab(holding:)) {
            facts.split = tab.layout?.orientation
        }
        return facts
    }

    func perform(
        _ action: CommandBar.Action, in destination: CommandBar.Destination, anchored: Bool, ending end: () -> Void
    ) {
        scope?.barActions.perform(action, in: destination, anchored: anchored, ending: end)
    }

    func commandBarEnded() {
        scope?.presentation.endPendingPane()
        scope?.features.focus.request(.commandBarDismissed)
    }

    func closeWindowHeldForBar() {
        if scope?.little?.isPresented == false { scope?.window?.close() }
    }
}

extension CommandBarSurroundings {
    @MainActor
    init(_ scope: WindowScope) {
        self.init(
            favicon: { [weak scope] content in
                guard let scope, let tab = scope.records.tab(holding: content) else { return nil }
                return (tab.isSplit ? nil : tab.icon).map(TabIconImage.image(for:)) ?? scope.rows.favicon(of: content)
            }, currentFavicon: { [weak scope] in scope?.front.page?.favicon },
            isUnderDialog: { [weak scope] in scope?.features.shownDialog != nil })
    }
}
