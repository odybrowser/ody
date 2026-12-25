import AppKit
import Foundation
import ODK
import Observation
import OdyApplication

@MainActor
@Observable
final class DownloadsStore {
    private(set) var openingWhenFinished: Set<DownloadItem.ID> = []
    @ObservationIgnored private let engine: any BrowserApplication
    @ObservationIgnored private let sidebar: SidebarStore

    init(engine: any BrowserApplication, sidebar: SidebarStore) {
        self.engine = engine
        self.sidebar = sidebar
        watch()
    }

    var entries: [DownloadItem] {
        let listed = Set(engine.allProfiles() + [SidebarProfile.defaultID])
        return sidebar.state.profiles.filter { listed.contains($0.id) }.flatMap { profile in
            [false, true].flatMap { isIncognito in
                let context = DownloadContext(profileID: profile.id, isIncognito: isIncognito)
                return downloads(in: context).items.filter { $0.file != nil }.map { DownloadItem($0, in: context) }
            }
        }
        .sorted { $0.startedAt > $1.startedAt }
    }

    var running: [DownloadItem] { entries.filter(\.isRunning) }

    var flyoutEntries: [DownloadItem] {
        Array(entries.lazy.filter { !$0.isFinished || $0.fileExists }.prefix(4))
    }

    var progress: Double? {
        let running = running
        guard !running.isEmpty else { return nil }
        let total = running.reduce(0) { $0 + ($1.totalBytes ?? 0) }
        let received = running.reduce(0) { $0 + $1.receivedBytes }
        return total > 0 ? min(1, Double(received) / Double(total)) : 0
    }

    var gone: Set<DownloadItem.ID> {
        Set(entries.filter { $0.hasEnded || $0.isFinished && !$0.fileExists }.map(\.id))
    }

    func toggleOpenWhenFinished(_ entry: DownloadItem) {
        guard entry.isRunning else { return }
        if openingWhenFinished.remove(entry.id) == nil { openingWhenFinished.insert(entry.id) }
    }

    func open(_ entry: DownloadItem) {
        if let file = entry.file { NSWorkspace.shared.open(file) }
    }

    func reveal(_ entry: DownloadItem) {
        if let file = entry.file { NSWorkspace.shared.activateFileViewerSelecting([file]) }
    }

    func copy(_ entry: DownloadItem) {
        guard let file = entry.file else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([file as NSURL])
    }

    func cancel(_ entry: DownloadItem) {
        downloads(in: entry.context).cancel(entry.id)
    }

    func removeFromHistory(_ entry: DownloadItem) {
        downloads(in: entry.context).remove(entry.id)
    }

    private func downloads(in context: DownloadContext) -> any Downloads {
        engine.browserContext(id: context.profileID, type: context.isIncognito ? .incognito : .normal).downloads
    }

    func trash(_ entry: DownloadItem) {
        guard let file = entry.file,
            (try? FileManager.default.trashItem(at: file, resultingItemURL: nil)) != nil
        else { return }
        removeFromHistory(entry)
    }

    func share(_ entry: DownloadItem, with service: NSSharingService.Name) {
        if let file = entry.file { NSSharingService(named: service)?.perform(withItems: [file]) }
    }

    private func watch() {
        withObservationTracking {
            _ = entries
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.openFinished()
                self?.watch()
            }
        }
    }

    private func openFinished() {
        guard !openingWhenFinished.isEmpty else { return }
        let entries = entries
        for id in openingWhenFinished {
            let entry = entries.first { $0.id == id }
            if entry?.isRunning == true { continue }
            openingWhenFinished.remove(id)
            if let entry, entry.isFinished { open(entry) }
        }
    }
}
