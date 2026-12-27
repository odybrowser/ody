import AppKit
import OdyApplication
import OdyDomain
import OdySwitcher

@MainActor
final class StoreTabCommands: CommandHandling {
    weak var scope: WindowScope?

    func state(of command: TabCommand) -> CommandState {
        guard let scope else { return .disabled }
        let records = scope.records
        let selected = scope.selection.current
        let order = scope.switching.ordered
        switch command {
        case .close:
            if scope.libraryModel.isPreviewing { return .hidden }
            let archives = selected.map { !records.keepsAddress($0) } ?? false
            let title =
                scope.peeks.front != nil
                ? "Close Peek"
                : !scope.picks.tabs.isEmpty ? "Archive Tabs" : archives ? "Archive Tab" : "Close Tab"
            return CommandState(isEnabled: true, title: title, isHidden: false)
        case .restoreLastClosed: return .enabled(scope.closing.canReopen)
        case .selectNext, .selectPrevious, .selectLast: return .enabled(!order.isEmpty)
        case .select(let index): return .enabled(order.indices.contains(index))
        case .cycleRecent: return .enabled
        case .togglePin:
            guard let selected, !records.isFavorite(selected) else { return .disabled }
            return CommandState(isEnabled: true, title: records.isPinned(selected) ? "Unpin Tab" : "Pin Tab")
        case .toggleFavorite:
            guard let selected else { return .disabled }
            return CommandState(
                isEnabled: true, title: records.isFavorite(selected) ? "Unfavorite Tab" : "Favorite Tab")
        case .duplicate: return .enabled(selected != nil && scope.picks.items.count == scope.picks.tabs.count)
        case .reset: return .enabled(scope.savedAddresses.canResetSelected)
        case .clearUnpinned: return .enabled(scope.closing.canClearTabs)
        case .resetPinned: return .enabled(scope.savedAddresses.canResetPinned)
        case .rename: return .enabled(selected.map { !records.isFavorite($0) } ?? false)
        }
    }

    func perform(_ command: TabCommand) {
        guard let scope else { return }
        switch command {
        case .close: close(in: scope)
        case .restoreLastClosed: scope.closing.reopenLast()
        case .selectNext: scope.switching.selectAdjacent(1)
        case .selectPrevious: scope.switching.selectAdjacent(-1)
        case .selectLast: scope.switching.select(at: scope.switching.ordered.count - 1)
        case .select(let index): scope.switching.select(at: index)
        case .cycleRecent(let forward): scope.features.switcher.cycle(forward ? .next : .previous)
        case .togglePin: scope.tabs.togglePin()
        case .toggleFavorite: scope.tabs.toggleFavorite()
        case .duplicate: scope.pageActions.duplicateSelection()
        case .reset: scope.savedAddresses.resetSelected()
        case .clearUnpinned: scope.closing.clearTabs()
        case .resetPinned: scope.savedAddresses.resetPinned()
        case .rename:
            scope.renameSelectedRow()
            scope.features.layout.revealCurrentTab()
        }
    }

    private func close(in scope: WindowScope) {
        let records = scope.records
        let rows = scope.picks.tabs
        let selected = scope.selection.current
        let split = selected.flatMap { records.tab(holding: $0) }.flatMap { $0.isSplit ? $0 : nil }
        if scope.peeks.front != nil {
            scope.peeks.close()
        } else if !rows.isEmpty {
            if let split, let selected, !rows.contains(split.id), !records.isFavorite(selected) {
                records.isPinned(selected)
                    ? scope.closing.closeSplitPages(split.id) : scope.closing.closeSplit(split.id)
            }
            scope.closing.archiveTogether(rows)
        } else if let selected {
            if split != nil, records.isFavorite(selected) {
                scope.selection.choose(nil, in: scope.selection.shownSpace)
            } else if let split, records.isPinned(selected) {
                scope.closing.closeSplitPages(split.id)
            } else {
                scope.closing.close(selected)
            }
        } else {
            scope.window?.performClose(nil)
        }
    }
}

@MainActor
final class StorePaneCommands: CommandHandling {
    weak var scope: WindowScope?

    func state(of command: PaneCommand) -> CommandState {
        guard let scope else { return .disabled }
        let count = scope.selection.presented.count
        switch command {
        case .add: return .enabled(scope.splits.canAddPane)
        case .focus(let index): return .enabled(count > 1 && index < count)
        default: return .enabled(count > 1)
        }
    }

    func perform(_ command: PaneCommand) {
        guard let scope else { return }
        let focused = scope.selection.current
        switch command {
        case .add: scope.splits.addPane()
        case .closeFocused: focused.map(scope.closing.close)
        case .separateFocused: focused.map(scope.splits.separate)
        case .maximizeFocused: scope.presentation.expandFocused()
        case .focusNext: scope.splits.switchToAdjacentPane(offset: 1)
        case .focusPrevious: scope.splits.switchToAdjacentPane(offset: -1)
        case .focus(let index): scope.splits.switchToPane(at: index)
        }
    }
}

@MainActor
final class StoreChromeCommands: CommandHandling {
    weak var scope: WindowScope?

    func state(of command: WindowChromeCommand) -> CommandState {
        CommandState(isEnabled: true, isOn: scope?.window?.level == .floating)
    }

    func perform(_ command: WindowChromeCommand) {
        scope?.window.map { $0.level = $0.level == .floating ? .normal : .floating }
    }
}
