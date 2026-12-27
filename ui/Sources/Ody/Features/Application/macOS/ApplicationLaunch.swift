import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyPersistence

@MainActor
enum ApplicationLaunch {
    static var presentsAlerts = true

    static func open(engine: any BrowserApplication, recovery: ImportRecoveryFiles, profiles: Set<UUID>?)
        -> (app: ApplicationScope?, launch: StorageLaunch)
    {
        let directory = AppEngine.dataDirectory
        let runtime = PageRuntime(engine: ODKEngine(engine))
        let opened = BrowserStorage.open(
            directory: directory, fallback: SidebarState.initial(), runtime: runtime, engine: engine,
            profiles: profiles)
        guard let storage = opened.storage else { return (nil, opened.launch) }
        if opened.launch.imported { handProfileNames(from: storage, to: engine) }
        let app = ApplicationScope(
            directory: directory, engine: engine, recovery: recovery, runtime: runtime, storage: storage)
        PageRouting.install(on: app)
        return (app, opened.launch)
    }

    private static func handProfileNames(from storage: BrowserStorage, to engine: any BrowserApplication) {
        guard let imported = try? storage.generation.application.lastImport() else { return }
        for attribute in imported.attributes where attribute.name == "pendingName" {
            engine.browserContext(id: attribute.source).setUserVisibleName(attribute.value)
        }
    }

    static func refuse(_ launch: StorageLaunch) -> Never {
        NSLog("Ody: storage did not open (%@): %@", launch.outcome, launch.failure ?? "")
        guard presentsAlerts else { exit(1) }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "\(name) could not open your data"
        alert.informativeText = """
            Nothing was changed. \(name) will quit so the saved data stays as it is.

            \(launch.outcome): \(launch.failure ?? "")
            """
        alert.addButton(withTitle: "Quit")
        alert.runModal()
        exit(1)
    }

    static func warn(about quarantined: [ContextQuarantine]) {
        guard !quarantined.isEmpty, presentsAlerts else { return }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Missing Profile!"
        alert.informativeText = """
            Looks like one or more of your Profiles is missing from this computer. \(name) has set their Spaces \
            aside and will show them again when the Profile returns.
            """
        alert.runModal()
    }
}
