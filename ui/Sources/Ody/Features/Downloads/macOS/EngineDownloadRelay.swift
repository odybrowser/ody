import Foundation
import ODK

@MainActor
final class EngineDownloadRelay {
    let downloads: any Downloads
    private var observers: [UUID: (DownloadEvent) -> Void] = [:]
    private var upstream: Task<Void, Never>?
    private var generation = 0
    private var hasHistory = false

    init(_ downloads: any Downloads) {
        self.downloads = downloads
    }

    deinit {
        upstream?.cancel()
    }

    func observe(replayingHistory: Bool, _ receive: @escaping (DownloadEvent) -> Void) -> UUID {
        let id = UUID()
        observers[id] = receive
        if upstream == nil {
            listen()
        } else if replayingHistory, hasHistory {
            receive(.initialized(downloads.items))
        }
        return id
    }

    func stop(_ id: UUID) {
        observers[id] = nil
        guard observers.isEmpty else { return }
        upstream?.cancel()
        upstream = nil
        hasHistory = false
    }

    private func listen() {
        generation += 1
        let events = downloads.events
        let generation = generation
        upstream = Task { [weak self] in
            for await event in events {
                guard let self, self.generation == generation, !Task.isCancelled else { return }
                self.send(event)
            }
        }
    }

    private func send(_ event: DownloadEvent) {
        if case .initialized = event { hasHistory = true }
        observers.values.forEach { $0(event) }
    }
}
