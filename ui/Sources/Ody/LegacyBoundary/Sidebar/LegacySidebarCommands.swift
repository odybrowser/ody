import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacySidebarCommands: SidebarCommands {
    weak var model: WindowModel?

    func perform(_ command: SidebarCommand) {
        guard let model else { return }
        switch command {
        case .select(let content): model.select(content.rawValue)
        case .selectSplit(let tab): model.selectSplitView(tab.rawValue)
        case .show(let content): model.show(content.rawValue)
        case .separatePage(let content): model.separatePage(of: content.rawValue)
        case .close(let content): model.close(content.rawValue)
        case .archivePinned(let content): model.archivePinned(content.rawValue)
        case .closeSplit(let tab): model.closeSplitView(tab.rawValue)
        case .closeSplitPages(let tab): model.closeSplitViewPages(tab.rawValue)
        case .toggleMute(let content): model.toggleMuted(content.rawValue)
        case .share(let content): model.shareThisTab(content.rawValue)
        case .renameTab(let content, let title): model.renameTab(content.rawValue, to: title)
        case .setTabIcon(let content, let icon): model.setTabIcon(content.rawValue, to: icon)
        case .renameSplit(let tab, let title): model.renameSplitView(tab.rawValue, to: title)
        case .setSplitIcon(let tab, let icon): model.setSplitViewIcon(tab.rawValue, to: icon)
        case .resetSplitNameAndIcon(let tab): model.resetSplitViewNameAndIcon(tab.rawValue)
        case .separate(let content): model.separateFromSplitView(content.rawValue)
        case .separateAll(let tab): model.separateAllSplitViewChildren(tab.rawValue)
        case .addPane(let tab):
            model.selectSplitView(tab.rawValue)
            model.addSplitViewPane()
        case .flipOrientation(let tab): model.flipSplitViewLayoutOrientation(tab.rawValue)
        case .duplicateSplit(let tab): model.duplicateSplitView(tab.rawValue)
        case .moveSplit(let tab, let space): model.moveItem(tab.rawValue, toSpace: space.rawValue)
        case .moveSplitToNewSpace(let tab):
            model.features.spaces.beginCreation(after: SpaceID(model.selectedSpaceID), moving: [.tab(tab)])
        case .toggleFolder(let folder): model.toggleFolderExpanded(folder.rawValue)
        case .renameFolder(let folder, let title): model.renameFolder(folder.rawValue, to: title)
        case .setFolderIcon(let folder, let icon): model.setFolderIcon(folder.rawValue, to: icon)
        case .endFolderEditing(let folder):
            if model.editingFolderID == folder.rawValue { model.editingFolderID = nil }
        case .openFolderWarning(let folder, let space):
            guard let warning = model.state.tree.folder(folder.rawValue)?.gitHub?.warning else { return }
            model.openRoutedLink(warning.destination, in: space.rawValue)
        case .toggleSelection(let item): model.toggleMultiSelection(Self.id(of: item))
        case .extendSelection(let item): model.extendMultiSelection(to: Self.id(of: item))
        case .clearSelection: model.clearMultiSelection()
        case .tookRename(let item):
            if model.renamingItemID == Self.id(of: item) { model.renamingItemID = nil }
        case .dismissFavoritesInvitation(let profile): model.dismissFavoritesHint(for: profile.rawValue)
        case .showSpace(let space): model.selectSpace(space.rawValue)
        case .pageSpace(let offset): model.selectAdjacentSpace(offset, canWrapAround: false)
        case .newNestedFolder(let folder): model.createNestedFolder(in: folder.rawValue)
        case .wrapInFolder(let items): model.createFolder(wrapping: items.map(Self.id))
        case .turnFolderIntoSpace(let folder): model.newSpaceFromFolder(folder.rawValue)
        case .copyLinks(let folder, let asMarkdown): model.copyAllLinks(in: folder.rawValue, asMarkdown: asMarkdown)
        case .duplicateFolder(let folder): model.duplicateFolder(folder.rawValue)
        case .deleteFolders(let folders):
            FolderDeletion.confirm(model.state.topLevelItemIDs(in: folders.map(\.rawValue))[...], in: model)
        case .moveItems(let items, let space): model.moveItems(items.map(Self.id), toSpace: space.rawValue)
        case .moveItemsToNewSpace(let items):
            model.features.spaces.beginCreation(after: SpaceID(model.selectedSpaceID), moving: items)
        case .undo: model.window?.undoManager?.undo()
        case .redo: model.window?.undoManager?.redo()
        }
    }

    func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool {
        model.map { LegacyDrop(model: $0, payload: .items(grab), placement: placement).commit() } ?? false
    }

    func open(_ link: URL, at placement: DropPlacement) -> Bool {
        model.map { LegacyDrop(model: $0, payload: .link, placement: placement).open(link) } ?? false
    }

    nonisolated static func id(of item: ItemID) -> UUID {
        switch item {
        case .tab(let tab): tab.rawValue
        case .folder(let folder): folder.rawValue
        }
    }
}
