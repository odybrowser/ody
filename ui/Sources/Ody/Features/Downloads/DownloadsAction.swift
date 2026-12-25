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

    package var command: DownloadCommand? {
        switch self {
        case .open: .open
        case .reveal: .reveal
        case .copy: .copy
        case .share(_, let service): .share(service)
        case .cancel: .cancel
        case .trash: .trash
        case .remove: .hide
        case .hidePrivately: nil
        }
    }
}

package enum DownloadShareService: Sendable {
    case message, airDrop
}
