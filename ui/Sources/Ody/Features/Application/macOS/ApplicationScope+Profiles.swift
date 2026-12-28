import ODK
import OdyApplication
import OdyIdentity

extension ApplicationScope {
    func createProfile(named name: String) async -> ProfileID? {
        guard let id = await engine.createBrowserContext(userVisibleName: name) else { return nil }
        let profile = ProfileID(id)
        SiteSearchMigrations.seed(engine.browserContext(id: id))
        guard (try? storage.openContext(profile)) != nil else { return nil }
        recognizeWindows()
        didCreateProfile(profile)
        return profile
    }

    func removeProfile(_ profile: ProfileID) -> Bool {
        let context = ContextID(profile: profile, mode: .regular)
        guard stores.directory.references.allSatisfy({ $0.context.profile != profile }) else { return false }
        for window in windows.all {
            runtime.endOwner(of: window.id, in: context)
            window.features.commandBar.forget(profile.rawValue)
        }
        guard engine.deleteBrowserContext(id: profile.rawValue) else { return false }
        storage.coordinator.closeContext(profile)
        features.accounts.profileRemoved(profile.rawValue)
        return true
    }

    func littleDestination(for profile: ProfileID) -> SpaceID? {
        let front = windows.regular.first {
            $0.window?.isMainWindow == true && $0.records.profile(of: $0.selection.shownSpace) == profile
        }
        let recent = lastSpace.flatMap { stores.directory.context(of: $0)?.profile == profile ? $0 : nil }
        return front?.selection.shownSpace ?? recent ?? firstSpace(of: profile)
    }

    var settingsClients: SettingsClients {
        SettingsClients(
            profiles: StoreProfileQueries(app: self), spaces: StoreSpaceRecords(stores: stores),
            keyBindings: keyBindings, adBlocker: adBlocker, linkRouting: linkRouting)
    }
}
