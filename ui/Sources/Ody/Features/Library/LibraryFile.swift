import Foundation

package enum LibraryFile: Identifiable, Equatable, Sendable {
    case download(DownloadItem)
    case media(MediaItem)

    package enum ID: Hashable, Sendable {
        case download(DownloadItem.ID)
        case media(URL)
    }

    package var id: ID {
        switch self {
        case .download(let item): .download(item.id)
        case .media(let item): .media(item.file)
        }
    }

    package var date: Date {
        switch self {
        case .download(let item): item.startedAt
        case .media(let item): item.date
        }
    }
}
