import AppKit
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLiveFolders

@MainActor
final class WindowSidebarCommands: SidebarCommands {
    weak var scope: WindowScope?
    private let moves: StoreSidebarCommands

    init(moves: StoreSidebarCommands) {
        self.moves = moves
    }

    func perform(_ command: SidebarCommand) {
        guard let scope else { return }
        scope.usage.performing(command.usage) { run(command, in: scope) }
    }

    private func run(_ command: SidebarCommand, in scope: WindowScope) {
        let shown = scope.selection.shownSpace
        switch command {
        case .select(let content): scope.switching.select(content)
        case .selectSplit(let tab): scope.splits.selectSplit(tab)
        case .show(let content): scope.switching.reveal(content)
        case .separatePage(let content): scope.pageActions.separatePage(of: content)
        case .close(let content): scope.closing.close(content)
        case .archivePinned(let content): scope.closing.archivePinned(content)
        case .closeSplit(let tab): scope.closing.closeSplit(tab)
        case .closeSplitPages(let tab): scope.closing.closeSplitPages(tab)
        case .toggleMute(let content): scope.pageActions.toggleMuted(content)
        case .share(let content): scope.pageActions.share(content)
        case .renameTab(let content, let title): scope.tabs.rename(content, to: title)
        case .setTabIcon(let content, let icon): scope.tabs.setIcon(icon, of: content)
        case .renameSplit(let tab, let title): scope.splits.rename(tab, to: title)
        case .setSplitIcon(let tab, let icon): scope.splits.setIcon(icon, of: tab)
        case .resetSplitNameAndIcon(let tab): scope.splits.resetNameAndIcon(tab)
        case .separate(let content): scope.splits.separate(content)
        case .separateAll(let tab): scope.splits.separateAll(tab)
        case .addPane(let tab):
            scope.splits.selectSplit(tab)
            scope.splits.addPane()
        case .flipOrientation(let tab): scope.splits.flip(tab)
        case .duplicateSplit(let tab): scope.splits.duplicate(tab)
        case .moveSplit(let tab, let space): scope.moves.move([.tab(tab)], to: space)
        case .moveSplitToNewSpace(let tab): scope.features.spaces.beginCreation(after: shown, moving: [.tab(tab)])
        case .toggleFolder(let folder): scope.state.toggle(folder)
        case .renameFolder(let folder, let title): scope.folders.rename(folder, to: title)
        case .setFolderIcon(let folder, let icon): scope.folders.setIcon(icon, of: folder)
        case .endFolderEditing(let folder):
            if scope.state.editingFolder == folder { scope.state.editingFolder = nil }
        case .openFolderWarning(let folder, let space):
            guard let warning = scope.app.liveFolders.folder(folder)?.warning else { return }
            scope.opening.openRouted(warning.destination, in: space)
        case .toggleSelection(let item): scope.picks.toggle(item)
        case .extendSelection(let item): scope.picks.extend(to: item)
        case .clearSelection: scope.picks.clear()
        case .tookRename(let item):
            if scope.state.renaming == item { scope.state.renaming = nil }
        case .dismissFavoritesInvitation(let profile): FavoritesHintPreferences.dismiss(for: profile)
        case .showSpace(let space): scope.switching.selectSpace(space)
        case .pageSpace(let offset): scope.switching.selectAdjacentSpace(offset, wrapping: false)
        case .newNestedFolder(let folder): _ = scope.folders.createNested(in: folder)
        case .wrapInFolder(let items): _ = scope.folders.wrap(items)
        case .turnFolderIntoSpace(let folder): scope.spaces.turnIntoSpace(folder)
        case .copyLinks(let folder, let asMarkdown): scope.links.copyAll(in: folder, asMarkdown: asMarkdown)
        case .duplicateFolder(let folder): scope.folders.duplicate(folder)
        case .deleteFolders(let folders): scope.folders.confirmDeletion(of: folders)
        case .moveItems(let items, let space): scope.moves.move(items, to: space)
        case .moveItemsToNewSpace(let items): scope.features.spaces.beginCreation(after: shown, moving: items)
        case .undo: scope.window?.undoManager?.undo()
        case .redo: scope.window?.undoManager?.redo()
        }
    }

    func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool {
        guard let scope else { return false }
        guard case .panes = placement else {
            let dropped = moves.drop(grab, at: placement)
            if dropped { scope.usage.note(placement.usage) }
            return dropped
        }
        guard let plan = moves.plan(in: scope.selection.shownSpace), let steps = plan.steps(for: grab, at: placement)
        else { return false }
        let arriving = grab.lead.tab.flatMap { scope.records.tab($0)?.contents.ids.elements } ?? []
        guard scope.splits.commit(steps.edits, taking: scope.selection.presented + arriving) else { return false }
        steps.shows.map(scope.switching.reveal)
        steps.awaits.map { scope.splits.addPane(at: $0.index, orientation: $0.orientation) }
        return true
    }

    func open(_ link: URL, at placement: DropPlacement) -> Bool {
        guard let scope, let plan = moves.plan(in: scope.selection.shownSpace), plan.accepts(linkAt: placement)
        else { return false }
        let opening = scope.opening
        let tab = opening.make(url: link)
        var content: ContentID?
        switch placement {
        case .join(let row, let last):
            guard let split = row.tab, let anchor = scope.records.tab(split)?.contents.ids.first,
                scope.splits.canAddPane(beside: anchor),
                let created = opening.insert(tab, atTopOf: scope.selection.shownSpace)
            else { return false }
            scope.splits.join([created], beside: anchor, at: last ? nil : 0, taking: [])
            content = created
        case .into(let folder): content = opening.insert(tab, into: .folder(folder), at: nil)
        case .list(let list, let index):
            guard let parent = plan.parent(of: list) else { return false }
            content = opening.insert(tab, into: parent, at: index)
        case .favorites, .panes: return false
        }
        guard let content else { return false }
        _ = scope.pages.ensure(content)
        return true
    }
}
