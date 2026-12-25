import Foundation

extension LibraryViewModel {
    package var previewedMedia: MediaItem? {
        shownMedia.flatMap { isCurrent($0) ? $0 : nil }
    }

    package func isShown(_ item: MediaItem) -> Bool {
        guard isCurrent(item), !captures.hidden.contains(item.file) else { return false }
        return !(item.privateDownload.map(downloads.privatelyHidden.contains) ?? false)
    }

    func isCurrent(_ item: MediaItem) -> Bool {
        item.privateDownload.map { downloads.item($0)?.context.isIncognito == true } ?? true
    }

    func hideFromMedia(_ file: URL, isPrivate: Bool) -> Bool {
        let file = MediaItem.canonicalFile(file)
        let owners = downloads.items.filter { $0.context.isIncognito && $0.file.map(MediaItem.canonicalFile) == file }
        guard isPrivate || !owners.isEmpty else { return attempt { try captures.hide(file) } }
        owners.forEach { downloads.perform(.hidePrivately($0.id)) }
        return true
    }

    func followPrivateOrigin() {
        let isPrivate = shownMedia?.privateDownload != nil || mediaOrder.contains { $0.privateDownload != nil }
        guard !hasEnded, !followsPrivateOrigin, isPrivate else { return }
        followsPrivateOrigin = true
        withObservationTracking {
            _ = downloads.items
        } onChange: { [weak self] in
            Task { @MainActor in self?.dropEndedPrivateMedia() }
        }
    }

    private func dropEndedPrivateMedia() {
        followsPrivateOrigin = false
        guard !hasEnded else { return }
        if mediaOrder.contains(where: { !isCurrent($0) }) { mediaOrder.removeAll { !isCurrent($0) } }
        if let shownMedia, !isCurrent(shownMedia) { closePreview() }
        followPrivateOrigin()
    }
}
