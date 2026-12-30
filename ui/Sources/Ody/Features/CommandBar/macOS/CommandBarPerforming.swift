import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class CommandBarPerforming {
    private unowned let scope: WindowScope

    init(scope: WindowScope) {
        self.scope = scope
    }

    func perform(
        _ action: CommandBar.Action, in destination: CommandBar.Destination, anchored: Bool, ending end: () -> Void
    ) {
        let pending = anchored ? nil : scope.presentation.pending
        let orientation = scope.presentation.pending?.orientation ?? .horizontal
        let selected = scope.selection.current
        scope.usage.note(.feature(.commandBar))
        end()
        scope.usage.performing(isForeground(action) ? .shows : nil) {
            run(action, in: destination, pending: pending, orientation: orientation, selected: selected)
        }
    }

    private func run(
        _ action: CommandBar.Action, in destination: CommandBar.Destination, pending: PendingPane?,
        orientation: TabLayout.Orientation, selected: ContentID?
    ) {
        let isLittle = scope.kind == .little
        switch action {
        case .switchTo(let content):
            guard let anchor = selected, let pending, scope.splits.canOpen(content, beside: anchor) else {
                return scope.switching.reveal(content)
            }
            scope.splits.join(
                [content], beside: anchor, at: pending.index, orientation: orientation, taking: [anchor, content])
            scope.switching.select(content)
        case .open(let url, background: false) where pending != nil, .openInSplitView(let url):
            guard !isLittle, let anchor = selected, scope.splits.canAddPane(beside: anchor),
                let list = scope.records.ordinaryList(in: scope.selection.shownSpace)
            else { return scope.opening.newTab(url) }
            let tab = scope.opening.make(url: url)
            guard let content = tab.contents.ids.first else { return }
            let joined = scope.splits.join(
                [], beside: anchor, taking: [anchor],
                after: [
                    .insertTab(tab, into: .container(list), at: 0),
                    .join(
                        tab.id, into: scope.records.tab(holding: anchor)?.id ?? tab.id, at: pending?.index,
                        orientation: orientation),
                ])
            guard joined else { return }
            scope.state.created(content)
            scope.switching.select(content)
        case .open(let url, background: true) where !isLittle:
            scope.opening.openInBackground(url, from: scope.front.page.map { PageID($0.id) })
        case .runCommand(let command): execute(command)
        case .open(let url, _):
            guard destination == .currentTab, let selected else { return scope.opening.newTab(url) }
            if let peek = scope.peeks.front {
                peek.load(url)
                scope.features.focus.request(.navigation, page: PageID(peek.id))
                return scope.usage.note(.activity)
            }
            if scope.policy.routesToLittle(url, from: selected) {
                return scope.others.openLittle(.internalLink(url), nil)
            }
            if let route = scope.policy.route(for: url, from: selected) {
                return scope.opening.openRouted(url, in: route.space)
            }
            if scope.policy.navigation(for: selected, to: url) == .newPage { return scope.opening.newTab(url) }
            scope.opening.load(url, in: selected)
            scope.usage.note(.activity)
        }
    }

    private func isForeground(_ action: CommandBar.Action) -> Bool {
        switch action {
        case .open(_, let background): !background
        case .openInSplitView, .switchTo: true
        case .runCommand: false
        }
    }

    private func execute(_ command: CommandAction) {
        let dismissBarWindow = scope.little?.isPresented == false
        let selected = scope.selection.current
        switch command.kind {
        case .menuItem(let id):
            if let item = CommandBarActions.menuItem(withTypeTravelID: id), let action = item.action {
                NSApp.sendAction(action, to: item.target, from: item)
            }
        case .openPreferencePane(let pane): scope.app.showSettings(pane, false)
        case .openChromiumSettings(let page):
            if let profile = scope.shownProfile { scope.app.openChromiumSettings(page, profile) }
        case .openAirTrafficControl: scope.app.showSettings(.links, true)
        case .focusSpace(let space): scope.switching.selectSpace(SpaceID(space))
        case .moveToSpace(let space):
            if let item = selected.flatMap(scope.records.item(of:)) { scope.moves.move([item], to: SpaceID(space)) }
        case .browserExtension(let id): scope.features.extensions.run(id)
        case .addExtension: scope.features.extensions.perform(.add)
        case .manageExtensions: scope.features.extensions.perform(.manage)
        case .renameCurrentTab: selected.map(askName)
        case .duplicateCurrentTab: selected.map(scope.pageActions.duplicate)
        case .resetCurrentTab: scope.savedAddresses.resetSelected()
        case .moveToFavorites, .removeFromFavorites: scope.tabs.toggleFavorite()
        case .muteAllTabs: scope.pageActions.setAllMuted(true)
        case .unmuteAllTabs: scope.pageActions.setAllMuted(false)
        case .convertToHorizontalSplitView, .convertToVerticalSplitView:
            if let tab = selected.flatMap(scope.records.tab(holding:)), tab.isSplit { scope.splits.flip(tab.id) }
        case .undoAction: scope.window?.undoManager?.undo()
        case .redoAction: scope.window?.undoManager?.redo()
        }
        if dismissBarWindow { scope.closeUnasked() }
    }

    private func askName(of content: ContentID) {
        guard let window = scope.window else { return }
        DialogSheet.present(on: window) { [scope] dismiss in
            TextInputDialog(
                title: "Rename Tab…", text: scope.saving.title(of: content), placeholder: "Keep it short and sweet!",
                confirmTitle: "Rename"
            ) { title in
                scope.tabs.rename(content, to: title)
                dismiss()
            } onCancel: {
                dismiss()
            }
        }
    }
}
