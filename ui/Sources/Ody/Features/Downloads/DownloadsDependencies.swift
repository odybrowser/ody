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
package struct DownloadsDependencies {
    package var contexts: () -> [DownloadContext]
    package var source: (DownloadContext) -> (any DownloadSource)?

    package init(
        contexts: @escaping () -> [DownloadContext], source: @escaping (DownloadContext) -> (any DownloadSource)?
    ) {
        self.contexts = contexts
        self.source = source
    }
}
