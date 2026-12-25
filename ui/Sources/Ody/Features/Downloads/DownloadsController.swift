import Foundation
import Observation

@MainActor
@Observable
package final class DownloadsController {
    package private(set) var items: [DownloadItem] = []
    package private(set) var openingWhenFinished: Set<DownloadItem.ID> = []
    package private(set) var privatelyHidden: Set<DownloadItem.ID> = []
    @ObservationIgnored private var records: [DownloadContext: [DownloadItem]] = [:]
    @ObservationIgnored private var sources: [DownloadContext: any DownloadSource] = [:]
    @ObservationIgnored private let dependencies: DownloadsDependencies
    @ObservationIgnored private let lifetime = ControllerLifetime()
    @ObservationIgnored private let contextsChanged = ChangeFlag()

    package init(dependencies: DownloadsDependencies) {
        self.dependencies = dependencies
    }

    package func start() {
        followCurrentContexts()
    }

    package func stop() {
        lifetime.end()
        sources.removeAll()
    }

    package func perform(_ action: DownloadsAction) {
        followCurrentContexts()
        guard !lifetime.hasEnded, let item = item(action.id), let source = sources[item.context] else { return }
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
        case .cancel: source.cancel(item.id)
        case .remove: source.remove(item.id)
        case .trash:
            guard let file = finishedFile(of: item), dependencies.files.trash(file) else { return }
            source.remove(item.id)
        case .hidePrivately:
            if item.context.isIncognito { privatelyHidden.insert(item.id) }
        }
    }

    private func finishedFile(of item: DownloadItem) -> URL? {
        item.isFinished ? item.file : nil
    }

    private func followCurrentContexts() {
        guard !lifetime.hasEnded, contextsChanged.lower() else { return }
        let contexts = withObservationTracking {
            dependencies.contexts()
        } onChange: { [contextsChanged, weak self] in
            contextsChanged.raise()
            Task { @MainActor in self?.followCurrentContexts() }
        }
        let eligible = Set(contexts)
        for context in sources.keys where !eligible.contains(context) { release(context) }
        for context in contexts where sources[context] == nil { follow(context) }
    }

    private func follow(_ context: DownloadContext) {
        guard let source = dependencies.source(context) else { return }
        sources[context] = source
        let changes = source.changes
        lifetime.run(context) { [weak self, weak source] in
            for await change in changes {
                guard let self, let source, !Task.isCancelled else { return }
                self.apply(change, from: source, in: context)
            }
        }
    }

    private func release(_ context: DownloadContext) {
        lifetime.cancel(context)
        sources[context] = nil
        records[context] = nil
        refresh()
    }

    private func apply(_ change: DownloadChange, from source: any DownloadSource, in context: DownloadContext) {
        followCurrentContexts()
        guard !lifetime.hasEnded, sources[context] === source else { return }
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
        forgetPrivateHides()
        openFinished()
    }

    private func forgetPrivateHides() {
        guard !privatelyHidden.isEmpty else { return }
        let hidden = privatelyHidden.intersection(items.lazy.filter(\.context.isIncognito).map(\.id))
        if hidden != privatelyHidden { privatelyHidden = hidden }
    }

    private func openFinished() {
        for id in openingWhenFinished {
            let item = item(id)
            if item?.isRunning == true { continue }
            openingWhenFinished.remove(id)
            guard let item, item.isFinished, sources[item.context] != nil, let file = item.file else { continue }
            dependencies.files.open(file)
        }
    }
}
