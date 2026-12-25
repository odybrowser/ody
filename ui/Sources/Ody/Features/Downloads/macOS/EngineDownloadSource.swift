import ODK
import OdyApplication

@MainActor
final class EngineDownloadSource: DownloadSource {
    private let relay: EngineDownloadRelay
    private let context: DownloadContext

    init(_ relay: EngineDownloadRelay, context: DownloadContext) {
        self.relay = relay
        self.context = context
    }

    var changes: AsyncStream<DownloadChange> {
        let (stream, continuation) = AsyncStream<DownloadChange>.makeStream()
        let context = context
        let observation = relay.observe(replayingHistory: true) {
            continuation.yield(DownloadChange($0, in: context))
        }
        continuation.onTermination = { [weak relay] _ in
            Task { @MainActor in relay?.stop(observation) }
        }
        return stream
    }

    func cancel(_ id: DownloadItem.ID) { relay.downloads.cancel(id) }
    func remove(_ id: DownloadItem.ID) { relay.downloads.remove(id) }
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
