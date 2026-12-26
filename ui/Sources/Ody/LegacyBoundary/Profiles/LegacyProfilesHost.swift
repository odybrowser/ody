import Foundation
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class LegacyProfilesHost: ProfilesHost {
    private weak var store: SidebarStore?
    private let engine: any BrowserApplication
    var front: () -> UUID? = { nil }

    init(store: SidebarStore, engine: any BrowserApplication) {
        self.store = store
        self.engine = engine
    }

    var defaultProfile: ProfileID { ProfileID(SidebarProfile.defaultID) }
    var frontProfile: ProfileID? { front().map(ProfileID.init) }

    func deletionFacts(of profile: ProfileID) -> ProfileDeletionFacts {
        let id = profile.rawValue
        return ProfileDeletionFacts(
            isKnown: store?.visibleProfiles(in: engine).contains { $0.id == id } ?? false,
            isDefault: id == SidebarProfile.defaultID,
            spaces: store?.state.allSpaces.count { $0.profileID == id } ?? 0,
            isImporting: store?.features.imports.history.running.contains(id) ?? false,
            hasPendingMove: store?.blocksProfileDeletion(id) ?? true)
    }

    func remove(_ profile: ProfileID) -> Bool { store?.removeProfile(profile.rawValue, from: engine) ?? false }
}
