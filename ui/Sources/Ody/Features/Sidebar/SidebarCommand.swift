import Foundation
import OdyDomain
import OdyIdentity

package enum SidebarCommand: Equatable, Sendable {
    case select(ContentID)
    case selectSplit(TabID)
    case show(ContentID)
    case separatePage(ContentID)
    case close(ContentID)
    case archivePinned(ContentID)
    case closeSplit(TabID)
    case closeSplitPages(TabID)
    case toggleMute(ContentID)
    case share(ContentID)
    case renameTab(ContentID, to: String)
    case setTabIcon(ContentID, to: String?)
    case renameSplit(TabID, to: String)
    case setSplitIcon(TabID, to: String?)
    case resetSplitNameAndIcon(TabID)
    case separate(ContentID)
    case separateAll(TabID)
    case addPane(TabID)
    case flipOrientation(TabID)
    case duplicateSplit(TabID)
    case moveSplit(TabID, to: SpaceID)
    case moveSplitToNewSpace(TabID)
    case toggleFolder(FolderID)
    case renameFolder(FolderID, to: String)
    case setFolderIcon(FolderID, to: String?)
    case endFolderEditing(FolderID)
    case openFolderWarning(FolderID, in: SpaceID)
    case toggleSelection(ItemID)
    case extendSelection(to: ItemID)
    case clearSelection
    case tookRename(ItemID)
    case dismissFavoritesInvitation(ProfileID)
    case showSpace(SpaceID)
    case pageSpace(by: Int)
    case newNestedFolder(FolderID)
    case wrapInFolder([ItemID])
    case turnFolderIntoSpace(FolderID)
    case copyLinks(FolderID, asMarkdown: Bool)
    case duplicateFolder(FolderID)
    case deleteFolders([FolderID])
    case moveItems([ItemID], to: SpaceID)
    case moveItemsToNewSpace([ItemID])
    case undo
    case redo
}

@MainActor
package protocol SidebarCommands: AnyObject {
    func perform(_ command: SidebarCommand)
    func drop(_ grab: SidebarGrab, at placement: DropPlacement) -> Bool
    func open(_ link: URL, at placement: DropPlacement) -> Bool
}
