import Foundation
import Observation

@MainActor
@Observable
package final class LibraryViewModel {
    private(set) var shownMedia: MediaItem?
    private var previewedDownloadID: DownloadItem.ID?
    private var previewingFlyout = false
    var mediaOrder: [MediaItem] = []

    @ObservationIgnored package let downloads: DownloadsController
    @ObservationIgnored package let captures: any LibraryCaptures
    @ObservationIgnored private let archive: any ArchiveReader
    @ObservationIgnored package let visits: VisitHistory
    @ObservationIgnored private let host: any LibraryHost
    @ObservationIgnored private(set) var hasEnded = false
    @ObservationIgnored var followsPrivateOrigin = false

    package init(dependencies: LibraryDependencies) {
        downloads = dependencies.downloads
        captures = dependencies.captures
        archive = dependencies.archive
        visits = VisitHistory(history: dependencies.history)
        host = dependencies.host
    }

    package var sections: [LibrarySection] { host.sections }
    package var profiles: [LibraryProfile] { host.profiles }
    package var flyoutSources: Set<FlyoutSource> { host.flyoutSources }
    package var historySource: HistorySource { host.historySource }
    package var archiveSpaces: [ArchiveSpace] { archive.spaces }
    package var previewedDownload: DownloadItem? { previewedDownloadID.flatMap(downloads.item) }
    package var isPreviewing: Bool { previewedMedia != nil || previewedDownload != nil }

    package func title(of section: LibrarySection) -> String {
        section == .archive ? historySource.title : section.title
    }

    package func archiveGroups(matching filter: ArchiveFilter, now: Date = .now) -> [HistoryGroup<ArchiveEntry>] {
        filter.groups(of: archive.entries, now: now)
    }

    package func visibleMedia(_ items: [MediaItem], matching search: String) -> [MediaItem] {
        items.filter { isShown($0) && $0.matches(search) }
    }

    package func report(_ error: any Error) {
        guard !hasEnded else { return }
        host.report(error)
    }

    package func sectionChanged(to section: LibrarySection?) {
        if section != .media, previewedMedia != nil { closePreview() }
        if section == .archive { visits.opened() } else { visits.end() }
    }

    package func end() {
        guard !hasEnded else { return }
        hasEnded = true
        visits.end()
        clearPreview()
    }

    package func perform(_ action: LibraryAction) {
        guard !hasEnded else { return }
        switch action {
        case .activate(let id): activate(id)
        case .previewFromFlyout(let id): previewFromFlyout(id)
        case .previewMedia(let item, let items):
            previewingFlyout = false
            mediaOrder = items
            show(.media(item))
        case .preview(let id): file(id).map(show)
        case .closePreview: closePreview()
        case .download(let command, let id): run(command, on: id)
        case .hideMedia(let item):
            guard hideFromMedia(item.file, isPrivate: item.privateDownload != nil) else { return }
            if shownMedia?.file == item.file { closePreview() }
        case .deleteCapture(let item): _ = attempt { try captures.remove(item.file) }
        case .editCapture(let item):
            if isPreviewing { closePreview() }
            host.perform(.editCapture(item.file))
        case .removeEditableCopy(let item): host.perform(.removeEditableCopy(item.file))
        case .window(let action): host.perform(action)
        }
    }

    private func activate(_ id: DownloadItem.ID) {
        guard let item = downloads.item(id) else { return }
        if item.isRunning {
            downloads.perform(.open(id))
        } else if item.isFinished, item.fileExists {
            previewingFlyout = false
            show(.download(item))
        }
    }

    private func previewFromFlyout(_ id: LibraryFile.ID) {
        guard let file = file(id) else { return }
        if case .download(let item) = file, item.isRunning { downloads.perform(.open(item.id)); return }
        guard canPreview(file) else { return }
        previewingFlyout = true
        show(file)
    }

    private func run(_ command: DownloadCommand, on id: DownloadItem.ID) {
        guard let item = downloads.item(id), item.allows(command) else { return }
        downloads.perform(command.action(on: id))
    }

    func attempt(_ work: () throws -> Void) -> Bool {
        do { try work(); return true } catch { host.report(error); return false }
    }

    private func show(_ file: LibraryFile) {
        switch file {
        case .media(let item):
            previewedDownloadID = nil
            shownMedia = item
            followPrivateOrigin()
        case .download(let item):
            shownMedia = nil
            previewedDownloadID = item.id
        }
    }

    func closePreview() {
        clearPreview()
        host.previewClosed()
    }

    private func clearPreview() {
        shownMedia = nil
        mediaOrder = []
        previewedDownloadID = nil
        previewingFlyout = false
    }
}

extension LibraryViewModel {
    var previewOrder: [LibraryFile] {
        if previewingFlyout { return flyoutEntries }
        if previewedMedia != nil { return mediaOrder.filter(isCurrent).map(LibraryFile.media) }
        return downloads.items.map(LibraryFile.download)
    }
}
