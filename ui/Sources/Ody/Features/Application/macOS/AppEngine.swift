import Foundation
import ODK
import OdyApplication

package struct ImportRecoveryFiles {
    let profiles: String
    let history: String

    package static let live = ImportRecoveryFiles(profiles: "PendingImport.json", history: "PendingHistory.json")
    package static let stub = ImportRecoveryFiles(
        profiles: "StubPendingImport.json", history: "StubPendingHistory.json")
}

package enum AppEngine {
    @MainActor
    package static func run(recovery: ImportRecoveryFiles, _ make: (URL) -> any BrowserApplication) -> Never {
        migrateDefaults()
        let incognitoDisabled = UserDefaults.standard.integer(forKey: "IncognitoModeAvailability") == 1
        let engine = make(AppEnvironment.dataDirectory)
        exit(
            engine.run {
                let opened = ApplicationLaunch.open(engine: engine, recovery: recovery)
                guard let app = opened.app else { ApplicationLaunch.refuse(opened.launch) }
                ApplicationDelegate.start(app: app, launch: opened.launch, incognitoDisabled: incognitoDisabled)
            })
    }

    package static func environment(_ name: String) -> String? { AppEnvironment.value(name) }

    @MainActor
    private static func migrateDefaults() {
        guard let domain = Bundle.main.bundleIdentifier,
            let legacy = ["org.odybrowser.Ody": "org.oa.Oa", "org.odybrowser.Ody.stub": "org.oa.Oa.stub"][domain]
        else { return }
        let defaults = UserDefaults.standard
        let marker = "didImportOaDefaults"
        let existing = defaults.persistentDomain(forName: domain) ?? [:]
        guard existing[marker] == nil else { return }
        for (key, value) in defaults.persistentDomain(forName: legacy) ?? [:] {
            guard key != RestoreWindowsPreference.throughAppKitKey else { continue }
            let destination = key.replacingOccurrences(of: legacy, with: domain)
            if existing[destination] == nil { defaults.set(value, forKey: destination) }
        }
        defaults.set(true, forKey: marker)
    }
}
