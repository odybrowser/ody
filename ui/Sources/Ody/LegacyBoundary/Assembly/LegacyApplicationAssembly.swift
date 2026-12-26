import Foundation
import ODK

@MainActor
final class LegacyApplicationAssembly {
    private let profilesHost: LegacyProfilesHost
    private let importHost: LegacyImportHost
    private let liveFolderHost: LegacyLiveFolderHost
    private let mediaHost: LegacyMediaHost

    init(store: SidebarStore, engine: any BrowserApplication, frontProfile: @escaping () -> UUID?) {
        profilesHost = LegacyProfilesHost(store: store, engine: engine)
        profilesHost.front = frontProfile
        store.features.profiles.host = profilesHost
        importHost = LegacyImportHost(store: store)
        store.features.imports.host = importHost
        liveFolderHost = LegacyLiveFolderHost(store: store)
        store.features.liveFolders.host = liveFolderHost
        mediaHost = LegacyMediaHost(store: store)
        store.features.media.host = mediaHost
    }
}

extension SettingsClients {
    @MainActor
    static func legacy(store: SidebarStore, engine: any BrowserApplication) -> SettingsClients {
        SettingsClients(
            profiles: LegacyProfileQueries(store: store, engine: engine), spaces: LegacySpaceRecords(store: store),
            keyBindings: store.keyBindings, adBlocker: store.adBlocker, linkRouting: store.linkRouting)
    }
}
