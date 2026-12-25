import Foundation
import ODK
import ODYCore
import Observation

/// Chromium's downloads for a profile, kept current by OdyCore's events as ADK's download manager is by ArcCore's.
@MainActor
@Observable
final class ChromiumDownloads: Downloads {
    private(set) var items: [Download] = []
    var events: AsyncStream<DownloadEvent> { downloadEvents.stream(initial: isInitialized ? items : nil) }
    @ObservationIgnored private let downloadEvents = DownloadEvents()
    @ObservationIgnored private var isInitialized = false
    @ObservationIgnored private let core: ODYDownloads?
    @ObservationIgnored private let delegate = DownloadsDelegate()

    init(core: ODYDownloads?) {
        self.core = core
        delegate.downloads = self
        core?.delegate = delegate
    }

    func pause(_ id: Download.ID) { core?.pauseDownload(withIdentifier: id) }
    func resume(_ id: Download.ID) { core?.resumeDownload(withIdentifier: id) }
    func cancel(_ id: Download.ID) { core?.cancelDownload(withIdentifier: id) }
    func remove(_ id: Download.ID) { core?.removeDownload(withIdentifier: id) }

    fileprivate func initialized(_ downloads: [Download]) {
        items = downloads.sorted { $0.startedAt < $1.startedAt }
        isInitialized = true
        downloadEvents.send(.initialized(items))
    }

    /// An event for a download the list lacks adds it: Chromium creates some before its history has loaded.
    fileprivate func changed(_ download: Download, created: Bool) {
        if let index = items.firstIndex(where: { $0.id == download.id }) {
            if items[index] != download { items[index] = download }
        } else {
            items.append(download)
        }
        if created { downloadEvents.send(.create(download)) } else { downloadEvents.sendUpdate(download) }
    }

    fileprivate func removed(_ id: Download.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        downloadEvents.send(.cancel(items.remove(at: index), shouldRemove: true))
    }
}

@MainActor
private final class DownloadsDelegate: NSObject, ODYDownloadsDelegate {
    weak var downloads: ChromiumDownloads?

    func downloadsDidInitialize(_ downloads: [ODYDownload]) {
        self.downloads?.initialized(downloads.map { Download(core: $0) })
    }

    func downloadWasCreated(_ download: ODYDownload) { downloads?.changed(Download(core: download), created: true) }
    func downloadWasUpdated(_ download: ODYDownload) { downloads?.changed(Download(core: download), created: false) }
    func downloadWasRemoved(withIdentifier identifier: String) { downloads?.removed(identifier) }
}

extension Download {
    @MainActor fileprivate init(core: ODYDownload) {
        let status: Status =
            switch core.state {
            case .complete: .finished
            case .cancelled: .cancelled
            case .interrupted: .failed
            default: core.targetFileURL == nil ? .notStarted : core.isPaused ? .paused : .inProgress
            }
        let page = (core.page?.delegate as? PageDelegate)?.content
        self.init(
            id: core.identifier, status: status, receivedBytes: core.receivedBytes,
            totalBytes: core.totalBytes > 0 ? core.totalBytes : nil, bytesPerSecond: core.bytesPerSecond,
            secondsRemaining: core.remainingSeconds < 0 ? nil : Int(core.remainingSeconds), file: core.targetFileURL,
            sourceURL: core.sourceURL, sourceDomain: core.sourceDomain, startedAt: core.startTime, pageID: page?.id,
            pageURL: page?.url,
            pageTitle: page?.title, pageSessionID: page?.tabSessionID)
    }
}
