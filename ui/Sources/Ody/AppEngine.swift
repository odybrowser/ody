import Foundation
import ODK

/// The stub can share a data directory and its sidebar with Chromium, but each owns a separate profile store, so
/// each executable names its own import records.
package struct ImportRecoveryFiles {
    let profiles: String
    let otherEngineProfiles: String
    let history: String

    package static let live = ImportRecoveryFiles(
        profiles: "PendingImport.json", otherEngineProfiles: "StubPendingImport.json", history: "PendingHistory.json")
    package static let stub = ImportRecoveryFiles(
        profiles: "StubPendingImport.json", otherEngineProfiles: "PendingImport.json",
        history: "StubPendingHistory.json")
}

package enum AppEngine {
    @MainActor
    package static func run(recovery: ImportRecoveryFiles, _ make: (URL) -> any BrowserApplication) -> Never {
        migrateDefaults()
        let incognitoDisabled = UserDefaults.standard.integer(forKey: "IncognitoModeAvailability") == 1
        let engine = make(dataDirectory)
        exit(
            engine.run {
                #if DEBUG
                    if CandidateConfiguration.storeDirectory != nil {
                        ApplicationLaunch.presentsAlerts = CandidateConfiguration.rehearsalScript == nil
                        let opened = ApplicationLaunch.open(
                            engine: engine, recovery: recovery, profiles: CandidateConfiguration.availableProfiles)
                        CandidateConfiguration.write(opened.launch, named: "StorageLaunch.report.json")
                        guard let app = opened.app else { ApplicationLaunch.refuse(opened.launch) }
                        return ApplicationDelegate.start(
                            app: app, launch: opened.launch, incognitoDisabled: incognitoDisabled)
                    }
                #endif
                LegacyApplicationDelegate.start(
                    engine: engine, recovery: recovery, incognitoDisabled: incognitoDisabled)
            })
    }

    static let dataDirectory: URL = {
        if let path = environment("DATA_DIRECTORY") {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // A development or test build uses a different encryption key, even when launched directly.
        if let identifier = Bundle.main.bundleIdentifier, identifier.hasPrefix("org.odybrowser.Ody.") {
            return support.appendingPathComponent(identifier, isDirectory: true)
        }
        let current = support.appendingPathComponent("Ody", isDirectory: true)
        let legacy = support.appendingPathComponent("Oa", isDirectory: true)
        if !FileManager.default.fileExists(atPath: current.path),
            (try? legacy.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        {
            return legacy
        }
        return current
    }()

    #if DEBUG
        @MainActor package static var engineControl: ((String, [String: String]) -> [String: String]?)?
    #endif

    package static func environment(_ name: String) -> String? {
        let values = ProcessInfo.processInfo.environment
        return values["ODY_" + name] ?? values["OA_" + name]
    }

    @MainActor
    static func migrateDefaults() {
        guard let domain = Bundle.main.bundleIdentifier,
            let legacy = ["org.odybrowser.Ody": "org.oa.Oa", "org.odybrowser.Ody.stub": "org.oa.Oa.stub"][domain]
        else { return }
        let defaults = UserDefaults.standard
        let marker = "didImportOaDefaults"
        let existing = defaults.persistentDomain(forName: domain) ?? [:]
        guard existing[marker] == nil else { return }
        for (key, value) in defaults.persistentDomain(forName: legacy) ?? [:] {
            // AppKit starts a new restoration archive for the new bundle ID. Recover the first windows from windows.json.
            guard key != RestoreWindowsPreference.throughAppKitKey else { continue }
            let destination = key.replacingOccurrences(of: legacy, with: domain)
            if existing[destination] == nil { defaults.set(value, forKey: destination) }
        }
        defaults.set(true, forKey: marker)
    }
}
