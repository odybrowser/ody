import Foundation
import ODK
import OdyApplication

@MainActor
final class EngineDownloadEvents {
    private final class Held {
        weak var relay: EngineDownloadRelay?
    }

    private let engine: any BrowserApplication
    private var held: [DownloadContext: Held] = [:]

    init(engine: any BrowserApplication) {
        self.engine = engine
    }

    func relay(for context: DownloadContext) -> EngineDownloadRelay {
        let type: BrowserContextType = context.isIncognito ? .incognito : .normal
        let downloads = engine.browserContext(id: context.profileID, type: type).downloads
        if let relay = held[context]?.relay, relay.downloads === downloads { return relay }
        let relay = EngineDownloadRelay(downloads)
        held = held.filter { $0.value.relay != nil }
        let entry = Held()
        entry.relay = relay
        held[context] = entry
        return relay
    }

    func listen(
        toRegularContextOf profileID: UUID, _ receive: @escaping (DownloadEvent) -> Void
    ) -> EngineDownloadListener {
        EngineDownloadListener(relay(for: DownloadContext(profileID: profileID)), receive)
    }
}

@MainActor
final class EngineDownloadListener {
    private let relay: EngineDownloadRelay
    private var observation: UUID?

    init(_ relay: EngineDownloadRelay, _ receive: @escaping (DownloadEvent) -> Void) {
        self.relay = relay
        observation = relay.observe(replayingHistory: false, receive)
    }

    deinit {
        guard let observation else { return }
        Task { @MainActor [relay] in relay.stop(observation) }
    }

    func cancel(_ id: Download.ID) {
        relay.downloads.cancel(id)
    }

    func end() {
        observation.map(relay.stop)
        observation = nil
    }
}
