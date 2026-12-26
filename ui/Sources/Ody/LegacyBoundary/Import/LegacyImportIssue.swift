import Foundation

enum LegacyImportIssue: Hashable, Codable {
    case emptySplit(UUID)
    case oversizedSplit(UUID, panes: Int)
    case paneNameDropped(UUID)
    case layoutNormalized(UUID)
    case liveLinkDropped(UUID)
    case misplacedFolder(UUID)
    case favoritesCopied(profile: UUID, space: UUID, count: Int)
    case unplacedFavorites(profile: UUID, count: Int)
    case ordinaryCopied(UUID, window: UUID)
    case archiveWithoutSpace(UUID)
    case archivedWhileOpen(UUID)
    case recoverableWindow(space: UUID)
    case selectionDropped(window: UUID, tab: UUID)
}
