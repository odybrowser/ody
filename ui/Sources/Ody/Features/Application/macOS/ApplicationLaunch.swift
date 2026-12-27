import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyPersistence

@MainActor
enum ApplicationLaunch {
    static var presentsAlerts = true
    static var scriptedRecovery: Int?

    static var name: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody" }

    static func open(engine: any BrowserApplication, recovery: ImportRecoveryFiles, profiles: Set<UUID>?)
        -> (app: ApplicationScope?, launch: StorageLaunch)
    {
        let directory = AppEngine.dataDirectory
        let runtime = PageRuntime(engine: ODKEngine(engine))
        let opened = BrowserStorage.open(directory: directory, runtime: runtime, engine: engine, profiles: profiles)
        guard let storage = opened.storage else { return (nil, opened.launch) }
        if opened.launch.fresh {
            engine.browserContext(id: BrowserProfile.initialID).setUserVisibleName(FirstGeneration.name)
        }
        if let imported = try? storage.generation.application.lastImport(),
            ImportedPreferences.claim(imported.record.importedAt)
        {
            for attribute in imported.attributes where attribute.name == "pendingName" {
                engine.browserContext(id: attribute.source).setUserVisibleName(attribute.value)
            }
            ImportedPreferences.seed(from: imported.attributes)
        }
        let app = ApplicationScope(
            directory: directory, engine: engine, recovery: recovery, runtime: runtime, storage: storage)
        PageRouting.install(on: app)
        return (app, opened.launch)
    }

    static func warn(about quarantined: [ContextQuarantine]) {
        let key = "quarantineWarnings"
        let current = Dictionary(
            quarantined.map { ($0.profile.rawValue.uuidString, $0.reason) }, uniquingKeysWith: { first, _ in first })
        let warned = UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
        UserDefaults.standard.set(current, forKey: key)
        let fresh = Set(current.filter { warned[$0.key] != $0.value }.values)
        guard presentsAlerts else { return }
        if fresh.contains("missingProfile") {
            show(
                "Missing Profile!",
                """
                Looks like one or more of your Profiles is missing from this computer. \(name) has set their Spaces \
                aside and will show them again when the Profile returns.
                """)
        }
        if fresh.contains("newerSchema") {
            show(
                "Some Spaces were saved by a newer version of \(name)",
                "\(name) has set them aside without changing them. Update \(name) to see them again.")
        }
        if !fresh.subtracting(["missingProfile", "newerSchema"]).isEmpty {
            show(
                "Some Spaces could not be read",
                """
                \(name) has set their data aside without changing it. Help ▸ Restore Data can bring back an earlier \
                copy of your sidebar.
                """)
        }
    }

    private static func show(_ message: String, _ text: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = text
        alert.runModal()
    }
}
