import Foundation

@MainActor
package protocol DownloadSource: AnyObject {
    var changes: AsyncStream<DownloadChange> { get }
    func cancel(_ id: DownloadItem.ID)
    func remove(_ id: DownloadItem.ID)
}

package enum DownloadChange: Sendable {
    case replaced([DownloadItem])
    case changed(DownloadItem)
    case removed(DownloadItem.ID)
}

@MainActor
package protocol DownloadFiles {
    func open(_ file: URL)
    func reveal(_ file: URL)
    func copy(_ file: URL)
    func share(_ file: URL, with service: DownloadShareService)
    func trash(_ file: URL) -> Bool
}

@MainActor
package struct DownloadsDependencies {
    package var contexts: () -> [DownloadContext]
    package var source: (DownloadContext) -> (any DownloadSource)?
    package var files: any DownloadFiles

    package init(
        contexts: @escaping () -> [DownloadContext], source: @escaping (DownloadContext) -> (any DownloadSource)?,
        files: any DownloadFiles
    ) {
        self.contexts = contexts
        self.source = source
        self.files = files
    }
}
