import CryptoKit
import Foundation
import OdyPersistence

enum LegacyImportFailure: Error, Equatable {
    case sourceUnreadable(String)
    case plan(String)
    case audit([String])
}

struct LegacySource {
    static let fileNames = ["sidebar.json", "windows.json", "StorableSessionRestorationData.json"]

    @MainActor
    static func isPresent(in directory: URL) -> Bool {
        let files = FileManager.default
        if files.fileExists(atPath: directory.appendingPathComponent("sidebar.json").path) { return true }
        let urls = (try? files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.contains { url in
            LegacySidebarCopy(url: url) != nil && (try? LegacyFiles.sidebar(from: Data(contentsOf: url))) != nil
        }
    }

    let state: LegacySidebar
    let windows: LegacyWindowsFile?
    let sessions: [LegacySessionKey: Int32]
    let files: [LegacySourceFile]
    let sessionsUnreadable: Bool
    let windowsUnreadable: Bool

    @MainActor
    static func read(
        directory: URL, sidebar: URL? = nil
    ) throws(LegacyImportFailure) -> LegacySource {
        let files = digests(in: directory)
        func data(_ name: String) -> Data? { try? Data(contentsOf: directory.appendingPathComponent(name)) }
        func present(_ name: String) -> Bool {
            FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
        }
        let chosen = sidebar ?? directory.appendingPathComponent("sidebar.json")
        guard let state = try? LegacyFiles.sidebar(from: Data(contentsOf: chosen)) else {
            throw .sourceUnreadable(chosen.lastPathComponent)
        }
        var windows: LegacyWindowsFile?
        if present("windows.json") {
            windows = data("windows.json").flatMap { try? LegacyFiles.windows(from: $0) }
            if windows == nil, sidebar == nil { throw .sourceUnreadable("windows.json") }
        }
        let sessions = data("StorableSessionRestorationData.json").flatMap {
            LegacyFiles.sessions(from: $0)
        }
        return LegacySource(
            state: state, windows: windows, sessions: sessions ?? [:], files: files,
            sessionsUnreadable: present("StorableSessionRestorationData.json") && sessions == nil,
            windowsUnreadable: present("windows.json") && windows == nil)
    }

    static func digests(in directory: URL) -> [LegacySourceFile] {
        fileNames.map { name in
            guard let data = try? Data(contentsOf: directory.appendingPathComponent(name)) else {
                return LegacySourceFile(name: name, bytes: nil, digest: nil)
            }
            return LegacySourceFile(name: name, bytes: data.count, digest: digest(of: data))
        }
    }

    static func text<Value: Encodable>(_ value: Value) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return (try? encoder.encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
