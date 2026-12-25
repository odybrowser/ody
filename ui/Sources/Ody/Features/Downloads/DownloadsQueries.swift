import Foundation

extension DownloadsController {
    package static let recentLimit = 4

    package func item(_ id: DownloadItem.ID) -> DownloadItem? {
        items.first { $0.id == id }
    }

    package func opensWhenFinished(_ id: DownloadItem.ID) -> Bool {
        openingWhenFinished.contains(id)
    }

    package var running: [DownloadItem] { items.filter(\.isRunning) }

    package var recent: [DownloadItem] {
        Array(items.lazy.filter { !$0.isFinished || $0.fileExists }.prefix(Self.recentLimit))
    }

    package var finishedFiles: [DownloadedFile] {
        items.compactMap { item in
            guard item.isFinished, let file = item.file else { return nil }
            return DownloadedFile(file: file, privateDownload: item.context.isIncognito ? item.id : nil)
        }
    }

    package var progress: Double? {
        let running = running
        guard !running.isEmpty else { return nil }
        let total = running.reduce(0) { $0 + ($1.totalBytes ?? 0) }
        let received = running.reduce(0) { $0 + $1.receivedBytes }
        return total > 0 ? min(1, Double(received) / Double(total)) : 0
    }

    package var gone: Set<DownloadItem.ID> {
        Set(items.filter { $0.hasEnded || $0.isFinished && !$0.fileExists }.map(\.id))
    }

    package func groups(matching filter: DownloadFilter, now: Date = .now) -> [DownloadGroup] {
        var groups: [DownloadGroup] = []
        for item in items where filter.matches(item) {
            let title = DownloadText.day(item.startedAt, now: now)
            if groups.last?.title == title {
                groups[groups.count - 1].items.append(item)
            } else {
                groups.append(DownloadGroup(title: title, items: [item]))
            }
        }
        return groups
    }
}
