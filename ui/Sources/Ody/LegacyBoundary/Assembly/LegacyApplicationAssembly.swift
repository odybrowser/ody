import Foundation
import ODK

@MainActor
final class LegacyApplicationAssembly {
    private let profilesHost: LegacyProfilesHost
    private let importHost: LegacyImportHost

    init(store: SidebarStore, engine: any BrowserApplication, frontProfile: @escaping () -> UUID?) {
        profilesHost = LegacyProfilesHost(store: store, engine: engine)
        profilesHost.front = frontProfile
        store.features.profiles.host = profilesHost
        importHost = LegacyImportHost(store: store)
        store.features.imports.host = importHost
    }
}
