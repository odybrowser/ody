import AppKit
import Foundation
import ODK
import OdyApplication

extension WindowModel {
    func receiveLittleDownload(_ event: DownloadEvent) {
        guard var downloads = little?.downloads.downloads else { return }
        switch event {
        case .create(let download):
            guard !downloads.contains(where: { $0.id == download.id }), let data = littleDownload(download) else {
                return
            }
            downloads.append(data)
        case .update(let download):
            guard let data = littleDownload(download) else { return }
            if let index = downloads.firstIndex(where: { $0.id == data.id }) {
                downloads[index] = data
            } else {
                downloads.append(data)
            }
        case .cancel(let download, let shouldRemove):
            guard let index = downloads.firstIndex(where: { $0.id == download.id }) else { return }
            downloads[index].status = .cancelled
            if shouldRemove { downloads.remove(at: index) }
        case .initialized, .failed, .paused:
            return
        }
        if downloads != little?.downloads.downloads { little?.downloads.downloads = downloads }
    }

    private func littleDownload(_ download: Download) -> DownloadData? {
        DownloadData(download, opensWhenFinished: self.downloads.opensWhenFinished(download.id))
    }

    func openLittleDownload(_ id: DownloadData.ID) {
        guard let data = little?.downloads.downloads.first(where: { $0.id == id }), data.status == .completed else {
            return
        }
        NSWorkspace.shared.open(data.localURL)
    }

    func closeLittleDownload(_ id: DownloadData.ID) {
        guard let index = little?.downloads.downloads.firstIndex(where: { $0.id == id }),
            let data = little?.downloads.downloads.remove(at: index)
        else { return }
        if data.status != .completed, data.status != .cancelled { cancelLittleDownload(id) }
    }
}
