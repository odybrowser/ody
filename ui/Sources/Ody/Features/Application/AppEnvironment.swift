import Foundation

package enum AppEnvironment {
    package static func value(_ name: String) -> String? {
        let values = ProcessInfo.processInfo.environment
        return values["ODY_" + name] ?? values["OA_" + name]
    }

    package static let dataDirectory: URL = {
        if let path = value("DATA_DIRECTORY") {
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
}
