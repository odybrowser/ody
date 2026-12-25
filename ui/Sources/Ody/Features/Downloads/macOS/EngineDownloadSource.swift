import ODK
import OdyApplication

@MainActor
final class EngineDownloadSource: DownloadSource {
    private let downloads: any Downloads
    private let context: DownloadContext

    init(_ downloads: any Downloads, context: DownloadContext) {
        self.downloads = downloads
        self.context = context
    }

    var changes: AsyncStream<DownloadChange> {
        let events = downloads.events
        let context = context
        return AsyncStream { continuation in
            let forwarding = Task {
                for await event in events { continuation.yield(DownloadChange(event, in: context)) }
                continuation.finish()
            }
            continuation.onTermination = { _ in forwarding.cancel() }
        }
    }

    func cancel(_ id: DownloadItem.ID) { downloads.cancel(id) }
    func remove(_ id: DownloadItem.ID) { downloads.remove(id) }
}

extension DownloadChange {
    fileprivate init(_ event: DownloadEvent, in context: DownloadContext) {
        self =
            switch event {
            case .initialized(let downloads): .replaced(downloads.map { DownloadItem($0, in: context) })
            case .create(let download), .update(let download), .failed(let download), .paused(let download):
                .changed(DownloadItem(download, in: context))
            case .cancel(let download, let shouldRemove):
                shouldRemove ? .removed(download.id) : .changed(DownloadItem(download, in: context))
            }
    }
}
