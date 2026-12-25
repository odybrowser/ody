import Foundation

package struct MediaItem: Identifiable, Hashable, Sendable {
    package let file: URL
    package let date: Date
    package let isMovie: Bool
    package var captureTitle: String?
    package var sourceURL: URL?
    package var privateDownload: DownloadItem.ID?

    package init(file: URL, date: Date, isMovie: Bool, captureTitle: String? = nil, sourceURL: URL? = nil) {
        self.file = file
        self.date = date
        self.isMovie = isMovie
        self.captureTitle = captureTitle
        self.sourceURL = sourceURL
    }

    package var id: URL { file }
    package var name: String { file.lastPathComponent }
    package var title: String { captureTitle ?? name }
    package var fileExists: Bool { FileManager.default.fileExists(atPath: file.path) }

    package func matches(_ search: String) -> Bool {
        search.isEmpty || name.localizedCaseInsensitiveContains(search)
            || title.localizedCaseInsensitiveContains(search)
    }

    package static func canonicalFile(_ file: URL) -> URL {
        file.absoluteURL.resolvingSymlinksInPath().standardizedFileURL
    }

    package static func newestFirst(_ lhs: Self, _ rhs: Self) -> Bool {
        lhs.date == rhs.date ? lhs.file.path < rhs.file.path : lhs.date > rhs.date
    }
}
