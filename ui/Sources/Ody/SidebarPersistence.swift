import Foundation

@MainActor
final class SidebarPersistence {
    private let directory: URL
    private let sidebarURL: URL
    private let windowsURL: URL
    private var written: [URL: Data] = [:]
    private var disabled: Set<URL> = []
    private var copied = false
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
    private let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    init(directory: URL) {
        self.directory = directory
        sidebarURL = directory.appendingPathComponent("sidebar.json")
        windowsURL = directory.appendingPathComponent("windows.json")
    }

    func loadSidebar() -> SidebarState? {
        load(SidebarSnapshot.self, from: sidebarURL, version: SidebarSnapshot.version) { try $0.state() }
    }

    func loadWindows() -> WindowsSnapshot? {
        load(WindowsSnapshot.self, from: windowsURL, version: WindowsSnapshot.version) { $0 }
    }

    @discardableResult
    func save(_ state: SidebarState, windows: WindowsSnapshot) -> Bool {
        let sidebar = write(SidebarSnapshot(state: state), to: sidebarURL)
        return write(windows, to: windowsURL) && sidebar
    }

    var hasSidebar: Bool { FileManager.default.fileExists(atPath: sidebarURL.path) }
    var canSaveSidebar: Bool { !disabled.contains(sidebarURL) }

    func commitImport(_ state: SidebarState, replacing current: SidebarState) throws {
        try state.validate()
        let data = try encoder.encode(SidebarSnapshot(state: state))
        let previous = try encoder.encode(SidebarSnapshot(state: current))
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let backup = directory.appendingPathComponent(SidebarBackup.name(for: .now))
        try previous.write(to: backup, options: .withoutOverwriting)
        try data.write(to: sidebarURL, options: .atomic)
        written[sidebarURL] = data
        copied = true
        prune()
    }

    func backups() -> [SidebarBackup] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls.compactMap(SidebarBackup.init).sorted { $0.date > $1.date }
    }

    func read(_ backup: SidebarBackup) throws -> SidebarState {
        try Self.sidebar(from: Data(contentsOf: backup.url))
    }

    func restore(_ backup: SidebarBackup) throws {
        let data = try Data(contentsOf: backup.url)
        _ = try Self.sidebar(from: data)
        keepCopy()
        try data.write(to: sidebarURL, options: .atomic)
        written[sidebarURL] = data
        disabled.remove(sidebarURL)
    }

    private func load<Snapshot: Decodable, Value>(
        _ type: Snapshot.Type, from url: URL, version supported: Int, _ convert: (Snapshot) throws -> Value
    ) -> Value? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        do {
            let data = try Data(contentsOf: url)
            let value = try convert(try Self.decode(type, from: data, version: supported))
            written[url] = data
            return value
        } catch {
            disabled.insert(url)
            NSLog("Ody: keeping %@ as it is, not saving it this launch: %@", url.lastPathComponent, "\(error)")
            return nil
        }
    }

    static func sidebar(from data: Data) throws -> SidebarState {
        try decode(SidebarSnapshot.self, from: data, version: SidebarSnapshot.version).state()
    }

    static func windows(from data: Data) throws -> WindowsSnapshot {
        try decode(WindowsSnapshot.self, from: data, version: WindowsSnapshot.version)
    }

    private static func decode<Snapshot: Decodable>(
        _ type: Snapshot.Type, from data: Data, version supported: Int
    ) throws -> Snapshot {
        let version = try decoder.decode(Versioned.self, from: data).version
        guard version <= supported else { throw SnapshotError.newerVersion(version) }
        return try decoder.decode(Snapshot.self, from: data)
    }

    private func write<Snapshot: Encodable>(_ snapshot: Snapshot, to url: URL) -> Bool {
        guard !disabled.contains(url) else { return true }
        do {
            let data = try encoder.encode(snapshot)
            guard written[url] != data else { return true }
            if url == sidebarURL, !copied { keepCopy() }
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try data.write(to: url, options: .atomic)
            written[url] = data
            return true
        } catch {
            NSLog("Ody: couldn't save %@: %@", url.lastPathComponent, "\(error)")
            return false
        }
    }

    private func keepCopy() {
        copied = true
        guard let saved = try? sidebarURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        else { return }
        let copy = directory.appendingPathComponent(SidebarBackup.name(for: saved))
        if !FileManager.default.fileExists(atPath: copy.path) {
            do {
                try FileManager.default.copyItem(at: sidebarURL, to: copy)
            } catch {
                NSLog("Ody: couldn't keep a copy of %@: %@", sidebarURL.lastPathComponent, "\(error)")
            }
        }
        prune()
    }

    private func prune() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = calendar.date(byAdding: .day, value: -10, to: today)!
        let weeks = calendar.date(byAdding: .month, value: -1, to: days)!
        let months = calendar.date(byAdding: .year, value: -1, to: weeks)!
        var kept: [Calendar.Component: Set<Date>] = [:]
        var todays = 0
        for backup in backups() {
            var keep = false
            if backup.date >= today {
                todays += 1
                keep = todays <= 10
            } else if let unit: Calendar.Component = backup.date >= days
                ? .day : backup.date >= weeks ? .weekOfYear : backup.date >= months ? .month : nil,
                let start = calendar.dateInterval(of: unit, for: backup.date)?.start
            {
                keep = kept[unit, default: []].insert(start).inserted
            }
            if !keep { try? FileManager.default.removeItem(at: backup.url) }
        }
    }
}

struct SidebarBackup: Hashable {
    let url: URL
    let date: Date

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss-SSS"
        return formatter
    }()

    static func name(for date: Date) -> String { "sidebar.\(formatter.string(from: date)).json" }

    init?(url: URL) {
        let name = url.lastPathComponent
        guard name.hasPrefix("sidebar."), name.hasSuffix(".json"),
            let date = Self.formatter.date(from: String(name.dropFirst("sidebar.".count).dropLast(".json".count)))
        else { return nil }
        self.url = url
        self.date = date
    }
}
