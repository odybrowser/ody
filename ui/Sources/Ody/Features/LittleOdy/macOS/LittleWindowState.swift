import AppKit
import ODK
import OdyApplication
import OdyIdentity

@MainActor
@Observable
final class LittleWindowState {
    var session: LittleBrowserSession
    var profile: ProfileID
    let showsProfileIndicators: Bool
    var isPresented = false
    private(set) var downloads: [DownloadData] = []
    @ObservationIgnored private var listener: EngineDownloadListener?
    @ObservationIgnored var opensWhenFinished: (Download.ID) -> Bool = { _ in false }

    init(session: LittleBrowserSession, profile: ProfileID, showsProfileIndicators: Bool) {
        self.session = session
        self.profile = profile
        self.showsProfileIndicators = showsProfileIndicators
    }

    func listen(to events: EngineDownloadEvents) {
        listener?.end()
        listener = events.listen(toRegularContextOf: profile.rawValue) { [weak self] in self?.receive($0) }
    }

    func end() {
        listener?.end()
        listener = nil
    }

    private func receive(_ event: DownloadEvent) {
        var downloads = downloads
        switch event {
        case .create(let download):
            guard !downloads.contains(where: { $0.id == download.id }), let data = data(of: download) else { return }
            downloads.append(data)
        case .update(let download):
            guard let data = data(of: download) else { return }
            if let index = downloads.firstIndex(where: { $0.id == data.id }) {
                downloads[index] = data
            } else {
                downloads.append(data)
            }
        case .cancel(let download, let shouldRemove):
            guard let index = downloads.firstIndex(where: { $0.id == download.id }) else { return }
            downloads[index].status = .cancelled
            if shouldRemove { downloads.remove(at: index) }
        case .initialized, .failed, .paused: return
        }
        if downloads != self.downloads { self.downloads = downloads }
    }

    private func data(of download: Download) -> DownloadData? {
        DownloadData(download, opensWhenFinished: opensWhenFinished(download.id))
    }

    func open(_ id: DownloadData.ID) {
        guard let data = downloads.first(where: { $0.id == id }), data.status == .completed else { return }
        NSWorkspace.shared.open(data.localURL)
    }

    func close(_ id: DownloadData.ID) {
        guard let index = downloads.firstIndex(where: { $0.id == id }) else { return }
        let data = downloads.remove(at: index)
        if data.status != .completed, data.status != .cancelled { listener?.cancel(id) }
    }
}
