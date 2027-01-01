import OdyDomain
import OdyIdentity

package enum OutlineCommand: Hashable, Sendable {
    case focusSidebar, revealCurrentTab, toggleSidebar, togglePinnedSection
    case newFolder
    case newFolderIn(SpaceID)
    case setAllFoldersExpanded(Bool)
    case toggleLiveFolder(FolderManagement, in: SpaceID)
}
