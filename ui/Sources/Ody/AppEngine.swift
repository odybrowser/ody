import Foundation
import ODK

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
        let engine = make(dataDirectory)
        exit(
            engine.run {
                var profiles: Set<UUID>?
                #if DEBUG
                    LaunchRehearsal.prepare()
                    profiles = LaunchRehearsal.availableProfiles
                #endif
                let opened = ApplicationLaunch.open(engine: engine, recovery: recovery, profiles: profiles)
                #if DEBUG
                    LaunchRehearsal.write(opened.launch, named: "StorageLaunch.report.json")
                #endif
                guard let app = opened.app else { ApplicationLaunch.refuse(opened.launch) }
                ApplicationDelegate.start(app: app, launch: opened.launch, incognitoDisabled: incognitoDisabled)
            })
    }

    static let dataDirectory: URL = {
        if let path = environment("DATA_DIRECTORY") {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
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
            guard key != RestoreWindowsPreference.throughAppKitKey else { continue }
            let destination = key.replacingOccurrences(of: legacy, with: domain)
            if existing[destination] == nil { defaults.set(value, forKey: destination) }
        }
        defaults.set(true, forKey: marker)
    }
}
