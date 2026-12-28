import ODK
import OdyApplication
import OdyIdentity
import OdyProfiles

@MainActor
final class StoreProfileQueries: ProfileQueries {
    private weak var app: ApplicationScope?

    init(app: ApplicationScope) {
        self.app = app
    }

    var profiles: [ProfileEntry] { app?.profiles ?? [] }

    func name(of profile: ProfileID) -> String { app?.name(of: profile) ?? "" }
}

@MainActor
final class StoreProfilesHost: ProfilesHost {
    weak var app: ApplicationScope?
    var front: () -> ProfileID? = { nil }

    var defaultProfile: ProfileID { ProfileID(BrowserProfile.initialID) }
    var frontProfile: ProfileID? { front() }

    func deletionFacts(of profile: ProfileID) -> ProfileDeletionFacts {
        guard let app else {
            return ProfileDeletionFacts(
                isKnown: false, isDefault: false, spaces: 0, isImporting: false, hasPendingMove: true)
        }
        return ProfileDeletionFacts(
            isKnown: app.profiles.contains { $0.id == profile }, isDefault: profile == defaultProfile,
            spaces: app.stores.directory.references.count { $0.context.profile == profile },
            windows: app.windowsOwningSpace(in: profile),
            isImporting: app.features.imports.history.running.contains(profile.rawValue),
            hasPendingMove: app.storage.transfers.blocksDeletion(of: profile))
    }

    func remove(_ profile: ProfileID) -> Bool { app?.removeProfile(profile) ?? false }
}
