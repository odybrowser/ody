import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyProfileQueries: ProfileQueries {
    private let store: SidebarStore
    private let engine: any BrowserApplication

    init(store: SidebarStore, engine: any BrowserApplication) {
        self.store = store
        self.engine = engine
    }

    var profiles: [ProfileEntry] {
        store.visibleProfiles(in: engine).map { ProfileEntry(id: ProfileID($0.id), name: $0.name) }
    }

    func name(of profile: ProfileID) -> String { engine.userVisibleName(of: profile.rawValue) ?? "" }
}
