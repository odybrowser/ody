import Foundation
import OdyIdentity

package enum TabEdit: Hashable, Sendable, Codable {
    case expect([Expectation])

    case recognizeWindow(WindowID)
    case retireWindow(WindowID)
    case addSpace(Space)
    case removeSpace(SpaceID)
    case renameSpace(SpaceID, to: String)
    case setSpaceIcon(SpaceID, to: String?)
    case setSpaceTheme(SpaceID, to: WindowTheme?)

    case insertTab(Tab, into: ParentID, at: Int?)
    case insertFolder(Folder, into: ParentID, at: Int?)
    case moveItems([ItemID], to: ParentID, at: Int?)
    case restoreItems([ItemPlace])
    case removeItems([ItemID])

    case join(TabID, into: TabID, at: Int?, orientation: TabLayout.Orientation?)
    case separate(ContentID, into: TabID)
    case moveContent(ContentID, to: Int)
    case removeContent(ContentID)
    case setLayout(TabID, TabLayout)
    case replaceShared(TabID, with: Tab, movingTo: ContainerKey, at: Int?)

    case reportPage(ContentID, title: String?, address: URL?)
    case setSavedAddress(ContentID, URL, title: String)
    case setMute(ContentID, MuteSetting?)
    case linkSession(ContentID, SessionLink?)
    case renameTab(TabID, to: String)
    case setTabIcon(TabID, to: String?)
    case markViewed(TabID, at: Date)
    case renameFolder(FolderID, to: String)
    case unnameFolder(FolderID)
    case setFolderIcon(FolderID, to: String?)
    case setFolderChoices(FolderID, to: ManagedFolderChoices?)

    case archive([TabID], ArchiveRecord.Reason, at: Date)
    case archiveContent(ContentID, ArchiveRecord.Reason, at: Date)
    case reopen(ClosedTab, fallback: ContainerKey)
    case reopenContent(ClosedContent, fallback: ContainerKey, from: WindowID? = nil)
    case restoreArchived(ArchiveEntryID, as: TabID, into: ContainerKey, at: Int?)
    case putArchive(ArchiveRecord)
    case deleteArchived(ArchiveEntryID)
    case clearArchive

    case putTransfer(TransferRecord)
    case deleteTransfer(MoveID)
}
