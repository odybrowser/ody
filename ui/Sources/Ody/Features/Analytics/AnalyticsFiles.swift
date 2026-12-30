import Foundation

package enum AnalyticsSetting: String, Codable, Sendable { case minimal, off }

package struct AnalyticsFiles: Sendable {
    private struct Control: Codable {
        var version = 1
        var setting: AnalyticsSetting
    }

    package enum Stored<Value> {
        case missing
        case unreadable
        case value(Value)
    }

    private let control: URL
    private let state: URL

    package init(directory: URL) {
        let folder = directory.appendingPathComponent("Analytics", isDirectory: true)
        control = folder.appendingPathComponent("control.json")
        state = folder.appendingPathComponent("state.json")
    }

    package func setting() -> AnalyticsSetting? {
        switch read(Control.self, from: control) {
        case .missing: return nil
        case .value(let stored) where stored.version == 1: return stored.setting
        case .value, .unreadable:
            write(.off)
            return .off
        }
    }

    @discardableResult
    package func write(_ setting: AnalyticsSetting) -> Bool { write(Control(setting: setting), to: control) }

    package func storedState() -> Stored<AnalyticsState> {
        switch read(AnalyticsState.self, from: state) {
        case .value(let stored) where stored.schema != AnalyticsState.schema: .unreadable
        case let stored: stored
        }
    }

    @discardableResult
    package func write(_ value: AnalyticsState) -> Bool { write(value, to: state) }

    @discardableResult
    package func removeState() -> Bool {
        try? FileManager.default.removeItem(at: state)
        guard FileManager.default.fileExists(atPath: state.path) else { return true }
        return (try? Data().write(to: state)) != nil
    }

    private func read<Value: Decodable>(_ type: Value.Type, from file: URL) -> Stored<Value> {
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return .value(try decoder.decode(type, from: Data(contentsOf: file)))
        } catch CocoaError.fileReadNoSuchFile {
            return .missing
        } catch {
            return .unreadable
        }
    }

    @discardableResult
    private func write(_ value: some Encodable, to file: URL) -> Bool {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try encoder.encode(value).write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
