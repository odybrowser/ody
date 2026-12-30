import ODK
import OdyApplication
import OdyIdentity

extension ApplicationScope {
    func createProfile(named name: String) async -> ProfileID? {
        guard let id = await engine.createBrowserContext(userVisibleName: name) else { return nil }
        let profile = ProfileID(id)
        guard (try? storage.openContext(profile)) != nil else {
            _ = engine.deleteBrowserContext(id: id)
            return nil
        }
        SiteSearchMigrations.seed(engine.browserContext(id: id))
        recognizeWindows()
        analytics.feature(.profiles)
        didCreateProfile(profile)
        return profile
    }

    func windowsOwningSpace(in profile: ProfileID) -> Int {
        guard let store = stores.store(ContextID(profile: profile, mode: .regular)) else { return 0 }
        return windows.all.count { store.records.ownSpace(of: $0.id) != nil }
    }

    func removeProfile(_ profile: ProfileID) -> Bool {
        let context = ContextID(profile: profile, mode: .regular)
        guard stores.directory.references.allSatisfy({ $0.context.profile != profile }),
            windowsOwningSpace(in: profile) == 0, storage.coordinator.canCloseContexts
        else { return false }
        for window in windows.all { runtime.endOwner(of: window.id, in: context) }
        guard engine.deleteBrowserContext(id: profile.rawValue) else { return false }
        storage.coordinator.closeContext(profile)
        for window in windows.all { window.features.commandBar.forget(profile.rawValue) }
        commandBarProfileStates.forget(profile.rawValue)
        features.accounts.profileRemoved(profile.rawValue)
        optimizer.sites.forget(profile)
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
            keyBindings: keyBindings, adBlocker: adBlocker, keptSites: optimizer.sites, linkRouting: linkRouting,
            analytics: analytics)
    }
}
