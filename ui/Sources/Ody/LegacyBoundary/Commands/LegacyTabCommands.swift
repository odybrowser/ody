import AppKit
import OdyApplication

@MainActor
final class LegacyTabCommands: CommandHandling {
    weak var model: WindowModel?
    var revealCurrentTab: () -> Void = {}

    func state(of command: TabCommand) -> CommandState {
        guard let model else { return .disabled }
        let state = model.state
        let selected = model.selectedTabID
        switch command {
        case .close:
            if model.libraryModel.isPreviewing { return .hidden }
            let archives = selected.map { !state.keepsAddress($0) } ?? false
            let title =
                model.peek != nil
                ? "Close Peek"
                : !model.multiSelectedTabIDs.isEmpty ? "Archive Tabs" : archives ? "Archive Tab" : "Close Tab"
            return CommandState(isEnabled: true, title: title, isHidden: false)
        case .restoreLastClosed: return .enabled(model.canRestoreLastClosed)
        case .selectNext, .selectPrevious: return .enabled(!model.selectableTabs.isEmpty)
        case .selectLast: return .enabled(!model.selectableTabs.isEmpty)
        case .select(let index): return .enabled(model.selectableTabs.indices.contains(index))
        case .cycleRecent: return .enabled
        case .togglePin:
            guard let selected, !state.isFavorite(selected) else { return .disabled }
            return CommandState(isEnabled: true, title: state.isPinned(selected) ? "Unpin Tab" : "Pin Tab")
        case .toggleFavorite:
            guard let selected else { return .disabled }
            return CommandState(
                isEnabled: true, title: state.isFavorite(selected) ? "Unfavorite Tab" : "Favorite Tab")
        case .duplicate:
            return .enabled(selected != nil && model.multiSelectedItemIDs.count == model.multiSelectedTabIDs.count)
        case .reset: return .enabled(model.canResetSelectedTab)
        case .clearUnpinned: return .enabled(model.canClearTabs)
        case .resetPinned: return .enabled(model.canResetPinnedTabs)
        case .rename: return .enabled(selected.map { !state.isFavorite($0) } ?? false)
        }
    }

    func perform(_ command: TabCommand) {
        guard let model else { return }
        switch command {
        case .close: close(in: model)
        case .restoreLastClosed: model.restoreLastClosed()
        case .selectNext: model.selectAdjacentTab(1)
        case .selectPrevious: model.selectAdjacentTab(-1)
        case .selectLast: model.selectTab(at: model.selectableTabs.count - 1)
        case .select(let index): model.selectTab(at: index)
        case .cycleRecent(let forward): model.highlightAdjacentRecentTab(forward ? .next : .previous)
        case .togglePin: model.togglePin()
        case .toggleFavorite: model.toggleFavorite()
        case .duplicate: model.duplicateSelection()
        case .reset: model.resetSelectedTab()
        case .clearUnpinned: model.clearTabs()
        case .resetPinned: model.resetPinnedTabs()
        case .rename:
            model.renameSelectedRow()
            revealCurrentTab()
        }
    }

    private func close(in model: WindowModel) {
        let state = model.state
        let rows = model.multiSelectedTabIDs
        if model.peek != nil {
            model.closePeek()
        } else if !rows.isEmpty {
            let split = model.selectedTabID.flatMap {
                rows.contains($0) || state.isFavorite($0) ? nil : state.splitViewID(containing: $0)
            }
            let pinned = model.selectedTabID.map(state.isPinned) ?? false
            if let split { pinned ? model.closeSplitViewPages(split) : model.closeSplitView(split) }
            model.archiveTabs(rows)
        } else if let tab = model.selectedTabID {
            if state.splitViewID(containing: tab) != nil, state.isFavorite(tab) {
                model.deselectSplitView()
            } else if state.isPinned(tab), let split = state.splitViewID(containing: tab) {
                model.closeSplitViewPages(split)
            } else {
                model.close(tab)
            }
        } else {
            model.window?.performClose(nil)
        }
    }
}

@MainActor
final class LegacyPaneCommands: CommandHandling {
    weak var model: WindowModel?

    func state(of command: PaneCommand) -> CommandState {
        guard let model else { return .disabled }
        let count = model.presentedTabIDs.count
        switch command {
        case .add: return .enabled(model.canAddSplitViewPane)
        case .focus(let index): return .enabled(count > 1 && index < count)
        default: return .enabled(count > 1)
        }
    }

    func perform(_ command: PaneCommand) {
        guard let model else { return }
        switch command {
        case .add: model.addSplitViewPane()
        case .closeFocused: model.selectedTabID.map { model.close($0) }
        case .separateFocused: model.selectedTabID.map(model.separateFromSplitView)
        case .maximizeFocused: model.expandFocusedSplitViewPane()
        case .focusNext: model.switchToAdjacentSplitViewPane(offset: 1)
        case .focusPrevious: model.switchToAdjacentSplitViewPane(offset: -1)
        case .focus(let index): model.switchToSplitViewPane(at: index)
        }
    }
}
