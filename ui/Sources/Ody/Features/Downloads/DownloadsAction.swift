package enum DownloadsAction: Sendable {
    case open(DownloadItem.ID)
    case reveal(DownloadItem.ID)
    case copy(DownloadItem.ID)
    case share(DownloadItem.ID, DownloadShareService)
    case cancel(DownloadItem.ID)
    case remove(DownloadItem.ID)
    case trash(DownloadItem.ID)
    case hidePrivately(DownloadItem.ID)

    package var id: DownloadItem.ID {
        switch self {
        case .open(let id), .reveal(let id), .copy(let id), .share(let id, _), .cancel(let id), .remove(let id),
            .trash(let id), .hidePrivately(let id):
            id
        }
    }
}

package enum DownloadShareService: Sendable {
    case message, airDrop
}
