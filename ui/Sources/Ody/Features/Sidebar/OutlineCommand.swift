import OdyDomain

package enum OutlineCommand: Hashable, Sendable, Codable {
    case focusSidebar, revealCurrentTab, toggleSidebar, togglePinnedSection
    case newFolder
    case newFolderIn(SpaceID)
    case setAllFoldersExpanded(Bool)
    case toggleGitHubFolder(SpaceID)
}
