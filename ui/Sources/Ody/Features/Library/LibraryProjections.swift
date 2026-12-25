import Foundation

extension LibraryViewModel {
    package static let flyoutLimit = 4

    package var flyoutEntries: [LibraryFile] {
        let sources = flyoutSources
        var recent = sources.contains(.downloads) ? downloads.recent.map(LibraryFile.download) : []
        if sources.contains(.captures) {
            let captures = captures.items.lazy.filter { self.canPreview(.media($0)) }
            recent += captures.prefix(Self.flyoutLimit).map(LibraryFile.media)
        }
        return Array(recent.sorted { $0.date > $1.date }.prefix(Self.flyoutLimit))
    }

    package var previewed: LibraryFile? {
        previewedMedia.map(LibraryFile.media) ?? previewedDownload.map(LibraryFile.download)
    }

    package func canPreview(_ file: LibraryFile) -> Bool {
        switch file {
        case .download(let item): item.isFinished && item.fileExists
        case .media(let item): !captures.hidden.contains(item.file) && item.fileExists
        }
    }

    package func file(_ id: LibraryFile.ID) -> LibraryFile? {
        switch id {
        case .download(let id): downloads.item(id).map(LibraryFile.download)
        case .media(let file):
            (previewOrder + flyoutEntries).first { $0.id == id }
                ?? captures.items.first { $0.file == file }.map(LibraryFile.media)
        }
    }

    package func adjacentPreview(_ offset: Int) -> LibraryFile? {
        guard offset == 1 || offset == -1, let current = previewed else { return nil }
        let order = previewOrder
        guard let index = order.firstIndex(where: { $0.id == current.id }) else { return nil }
        var candidate = index + offset
        while order.indices.contains(candidate) {
            if canPreview(order[candidate]) { return order[candidate] }
            candidate += offset
        }
        return nil
    }

    package func flyoutSubtitle(_ item: DownloadItem) -> String {
        item.isFinished
            ? DownloadText.age(item.startedAt)
            : DownloadText.subtitle(item, opening: downloads.opensWhenFinished(item.id))
    }
}
