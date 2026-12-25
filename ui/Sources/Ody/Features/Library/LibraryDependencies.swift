import Foundation

package struct LibraryProfile: Identifiable, Equatable, Sendable {
    package let id: UUID
    package let name: String

    package init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

@MainActor
package protocol LibraryCaptures: AnyObject {
    var items: [MediaItem] { get }
    var hidden: Set<URL> { get }
    var revisions: [URL: UUID] { get }
    func hide(_ file: URL) throws
    func remove(_ file: URL) throws
}

@MainActor
package protocol LibraryHost {
    var sections: [LibrarySection] { get }
    var profiles: [LibraryProfile] { get }
    var flyoutSources: Set<FlyoutSource> { get }
    func perform(_ action: LibraryWindowAction)
    func report(_ error: any Error)
    func previewClosed()
}

@MainActor
package struct LibraryDependencies {
    package var downloads: DownloadsController
    package var captures: any LibraryCaptures
    package var archive: any ArchiveReader
    package var host: any LibraryHost

    package init(
        downloads: DownloadsController, captures: any LibraryCaptures, archive: any ArchiveReader,
        host: any LibraryHost
    ) {
        self.downloads = downloads
        self.captures = captures
        self.archive = archive
        self.host = host
    }
}
