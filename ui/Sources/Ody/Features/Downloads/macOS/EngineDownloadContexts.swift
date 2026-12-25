import Foundation
import ODK
import OdyApplication

@MainActor
struct EngineDownloadContexts {
    let engine: any BrowserApplication
    let events: EngineDownloadEvents
    let recordedProfiles: () -> [UUID]

    var eligible: [DownloadContext] {
        let available = availableProfiles
        return recordedProfiles().filter(available.contains).flatMap { profileID in
            [false, true].map { DownloadContext(profileID: profileID, isIncognito: $0) }
        }
    }

    func source(for context: DownloadContext) -> (any DownloadSource)? {
        guard availableProfiles.contains(context.profileID) else { return nil }
        return EngineDownloadSource(events.relay(for: context), context: context)
    }

    private var availableProfiles: Set<UUID> {
        Set(engine.allProfiles() + [BrowserProfile.initialID])
    }
}

extension DownloadsDependencies {
    static func engine(
        _ engine: any BrowserApplication, events: EngineDownloadEvents, recordedProfiles: @escaping () -> [UUID]
    ) -> Self {
        let contexts = EngineDownloadContexts(engine: engine, events: events, recordedProfiles: recordedProfiles)
        return DownloadsDependencies(
            contexts: { contexts.eligible }, source: contexts.source(for:), files: DownloadFileActions())
    }
}
