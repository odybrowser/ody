import Foundation
import Observation

@MainActor
@Observable
package final class DownloadsController {
    package private(set) var items: [DownloadItem] = []
    package private(set) var openingWhenFinished: Set<DownloadItem.ID> = []
    @ObservationIgnored private var records: [DownloadContext: [DownloadItem]] = [:]
    @ObservationIgnored private var sources: [DownloadContext: any DownloadSource] = [:]
    @ObservationIgnored private let dependencies: DownloadsDependencies
    @ObservationIgnored private let lifetime = ControllerLifetime()

    package init(dependencies: DownloadsDependencies) {
        self.dependencies = dependencies
    }

    package func start() {
        followContexts()
    }

    package func stop() {
        lifetime.end()
        sources.removeAll()
    }

    package func perform(_ action: DownloadsAction) {
        guard !lifetime.hasEnded, let item = item(action.id) else { return }
        switch action {
        case .open:
            if item.isFinished {
                item.file.map(dependencies.files.open)
            } else if item.isRunning, openingWhenFinished.remove(item.id) == nil {
                openingWhenFinished.insert(item.id)
            }
        case .reveal: finishedFile(of: item).map(dependencies.files.reveal)
        case .copy: finishedFile(of: item).map(dependencies.files.copy)
        case .share(_, let service): finishedFile(of: item).map { dependencies.files.share($0, with: service) }
        case .cancel: sources[item.context]?.cancel(item.id)
        case .remove: sources[item.context]?.remove(item.id)
        case .trash:
            guard let file = finishedFile(of: item), dependencies.files.trash(file) else { return }
            sources[item.context]?.remove(item.id)
        }
    }

    private func finishedFile(of item: DownloadItem) -> URL? {
        item.isFinished ? item.file : nil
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
        if placed != items { items = placed }
        openFinished()
    }

    private func openFinished() {
        for id in openingWhenFinished {
            let item = item(id)
            if item?.isRunning == true { continue }
            openingWhenFinished.remove(id)
            if let item, item.isFinished, let file = item.file { dependencies.files.open(file) }
        }
    }
}
