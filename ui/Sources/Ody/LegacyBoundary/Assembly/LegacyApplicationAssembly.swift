import Foundation
import ODK

@MainActor
final class LegacyApplicationAssembly {
    private let profilesHost: LegacyProfilesHost

    init(store: SidebarStore, engine: any BrowserApplication, frontProfile: @escaping () -> UUID?) {
        profilesHost = LegacyProfilesHost(store: store, engine: engine)
        profilesHost.front = frontProfile
        store.features.profiles.host = profilesHost
    }
}
