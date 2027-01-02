import Foundation

package enum LibraryAction {
    case activate(DownloadItem.ID)
    case previewFromFlyout(LibraryFile.ID)
    case previewMedia(MediaItem, among: [MediaItem])
    case preview(LibraryFile.ID)
    case closePreview
    case download(DownloadCommand, DownloadItem.ID)
    case hideMedia(MediaItem)
    case deleteCapture(MediaItem)
    case editCapture(MediaItem)
    case removeEditableCopy(MediaItem)
    case window(LibraryWindowAction)
}

package enum LibraryWindowAction: Sendable {
    case show(LibrarySection?)
    case exit
    case openSource(URL)
    case setFlyoutSource(FlyoutSource, shown: Bool)
    case peekArchived(UUID)
    case restoreArchived(UUID)
    case deleteArchived(UUID)
    case setHistorySource(HistorySource)
    case openVisit(URL)
    case editCapture(URL)
    case removeEditableCopy(URL)
}
