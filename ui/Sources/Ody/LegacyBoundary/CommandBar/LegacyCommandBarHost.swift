import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyCommandBarHost: CommandBarHost {
    weak var model: WindowModel?

    var selection: CommandBarSelection {
        CommandBarSelection(
            space: SpaceID(model?.selectedSpaceID ?? UUID()), content: model?.selectedTabID.map { ContentID($0) })
    }

    var shownContext: (any BrowserContext)? {
        guard let model, let profile = model.shownProfileID else { return nil }
        return model.context(for: profile)
    }

    func opening(_ destination: CommandBar.Destination) -> CommandBarOpening? {
        guard let model, destination == .newTab || model.dialog == nil else { return nil }
        let edited = destination == .currentTab ? model.selectedTabID : nil
        guard let profile = edited.map({ model.profile(containing: $0)?.id }) ?? model.shownProfileID else {
            return nil
        }
        return CommandBarOpening(
            destination: edited == nil ? .newTab : .currentTab, context: model.context(for: profile),
            currentURL: edited == nil ? nil : model.frontPage?.url ?? model.address,
            usesPicks: model.sidebarContext != .incognito)
    }

    func commands() -> [CommandAction] { model.map { CommandBarActions.snapshot(for: facts(of: $0)) } ?? [] }

    private func facts(of model: WindowModel) -> CommandActionFacts {
        let state = model.state
        let selected = model.selectedTabID
        let main = model.sidebarContext == .global
        let pages = model.allLivePages
        var facts = CommandActionFacts(
            settingsShortcut: model.keyBindings.state.shortcut(for: "viewPreferences"), movesTab: selected != nil,
            extensions: model.sidebarContext == .incognito ? nil : model.features.extensions.actions,
            hasSound: pages.contains { $0.isAudible && !$0.isMuted }, hasMuted: pages.contains { $0.isMuted },
            undo: model.window?.undoManager)
        if main, model.features.spaces.creation == nil {
            facts.otherSpaces = state.spaces.filter { $0.id != model.selectedSpaceID }.map {
                SpaceEntry($0, isShared: true)
            }
        }
        if let selected, !model.isLittle {
            let saved = state.keepsAddress(selected) ? state.tree.tab(selected)?.url : nil
            let live = model.liveURL(of: selected)
            facts.tab = CommandActionFacts.Tab(
                canReset: saved != nil && live != nil && live != saved,
                isFavorite: main ? state.isFavorite(selected) : nil)
        }
        if model.presentedTabIDs.count > 1, let split = selected.flatMap(state.splitViewID(containing:)) {
            facts.split = state.splitView(split)?.layoutOrientation.tabOrientation
        }
        return facts
    }

    func perform(
        _ action: CommandBar.Action, in destination: CommandBar.Destination, anchored: Bool, ending end: () -> Void
    ) {
        model?.perform(action, in: destination, anchored: anchored, ending: end)
    }

    func commandBarEnded() { model?.commandBarEnded() }

    func closeWindowHeldForBar() {
        if model?.little?.isPresented == false { model?.window?.close() }
    }
}

extension CommandBarSurroundings {
    @MainActor
    init(_ model: WindowModel) {
        self.init(
            favicon: { [weak model] content in
                guard let model, let tab = model.state.tree.tab(content.rawValue) else { return nil }
                return model.favicon(for: tab)
            }, currentFavicon: { [weak model] in model?.frontPage?.favicon },
            isUnderDialog: { [weak model] in model?.dialog != nil })
    }
}
