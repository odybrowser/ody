package enum LibrarySection: String, CaseIterable, Codable, Sendable {
    case media = "MediaPage"
    case downloads = "DownloadsPage"
    case spaces = "SpacesPage"
    case archive = "ArchivePage"

    package var title: String {
        switch self {
        case .media: "Media"
        case .downloads: "Downloads"
        case .spaces: "Spaces"
        case .archive: "Archived Tabs"
        }
    }

    package var symbol: String {
        switch self {
        case .media: "photo.on.rectangle.angled"
        case .downloads: "arrow.down.circle"
        case .spaces: "square.on.square"
        case .archive: "archivebox"
        }
    }
}
