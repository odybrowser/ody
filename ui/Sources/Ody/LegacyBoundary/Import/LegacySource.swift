import CryptoKit
import Foundation
import OdyPersistence

enum LegacyImportFailure: Error, Equatable {
    case sourceUnreadable(String)
    case sourceChanged
    case plan(String)
    case audit([String])
}

struct LegacySource {
    static let fileNames = ["sidebar.json", "windows.json", "StorableSessionRestorationData.json"]

    let state: SidebarState
    let windows: WindowsSnapshot?
    let sessions: [SessionRestorationClient.Key: Int32]
    let files: [LegacySourceFile]
    let sessionsUnreadable: Bool
    let windowsUnreadable: Bool

    @MainActor
    static func read(
        directory: URL, fallback: SidebarState, sidebar: URL? = nil
    ) throws(LegacyImportFailure) -> LegacySource {
        let files = digests(in: directory)
        func data(_ name: String) -> Data? { try? Data(contentsOf: directory.appendingPathComponent(name)) }
        func present(_ name: String) -> Bool {
            FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
        }
        var state = fallback
        if let sidebar {
            guard let decoded = try? SidebarPersistence.sidebar(from: Data(contentsOf: sidebar)) else {
                throw .sourceUnreadable(sidebar.lastPathComponent)
            }
            state = decoded
        } else if present("sidebar.json") {
            guard let decoded = data("sidebar.json").flatMap({ try? SidebarPersistence.sidebar(from: $0) }) else {
                throw .sourceUnreadable("sidebar.json")
            }
            state = decoded
        }
        var windows: WindowsSnapshot?
        if present("windows.json") {
            windows = data("windows.json").flatMap { try? SidebarPersistence.windows(from: $0) }
            if windows == nil, sidebar == nil { throw .sourceUnreadable("windows.json") }
        }
        let sessions = data("StorableSessionRestorationData.json").flatMap {
            SessionRestorationClient.mapping(from: $0)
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
