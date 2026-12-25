import AppKit
import Foundation
import Observation
import OdyApplication

@MainActor
@Observable
final class DownloadsStore {
    private(set) var entries: [DownloadItem] = []
    private(set) var openingWhenFinished: Set<DownloadItem.ID> = []
    @ObservationIgnored private var records: [DownloadContext: [DownloadItem]] = [:]
    @ObservationIgnored private var sources: [DownloadContext: any DownloadSource] = [:]
    @ObservationIgnored private let dependencies: DownloadsDependencies
    @ObservationIgnored private let lifetime = ControllerLifetime()

    init(dependencies: DownloadsDependencies) {
        self.dependencies = dependencies
    }

    func start() {
        followContexts()
    }

    func stop() {
        lifetime.end()
        sources.removeAll()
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
        sources[entry.context]?.cancel(entry.id)
    }

    func removeFromHistory(_ entry: DownloadItem) {
        sources[entry.context]?.remove(entry.id)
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

    private func followContexts() {
        guard !lifetime.hasEnded else { return }
        let contexts = withObservationTracking {
            dependencies.contexts()
        } onChange: { [weak self] in
            Task { @MainActor in self?.followContexts() }
        }
        let eligible = Set(contexts)
        for context in sources.keys where !eligible.contains(context) { release(context) }
        for context in contexts where sources[context] == nil { follow(context) }
    }

    private func follow(_ context: DownloadContext) {
        guard let source = dependencies.source(context) else { return }
        sources[context] = source
        let changes = source.changes
        lifetime.run(context) { [weak self] in
            for await change in changes { self?.apply(change, in: context) }
        }
    }

    private func release(_ context: DownloadContext) {
        lifetime.cancel(context)
        sources[context] = nil
        records[context] = nil
        refresh()
    }

    private func apply(_ change: DownloadChange, in context: DownloadContext) {
        guard sources[context] != nil else { return }
        var items = records[context] ?? []
        switch change {
        case .replaced(let all): items = all
        case .changed(let item):
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index] = item
            } else {
                items.append(item)
            }
        case .removed(let id): items.removeAll { $0.id == id }
        }
        records[context] = items
        refresh()
    }

    private func refresh() {
        let placed = records.values.joined().filter { $0.file != nil }
            .sorted { ($0.startedAt, $0.id) > ($1.startedAt, $1.id) }
        if placed != entries { entries = placed }
        openFinished()
    }

    private func openFinished() {
        for id in openingWhenFinished {
            let entry = entries.first { $0.id == id }
            if entry?.isRunning == true { continue }
            openingWhenFinished.remove(id)
            if let entry, entry.isFinished { open(entry) }
        }
    }
}
