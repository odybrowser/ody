import Foundation
import Observation
import OdyIdentity

@MainActor
@Observable
package final class KeptSites {
    package private(set) var saved: [ProfileID: [String]] = [:]
    package private(set) var unsaved: [ContextID: Set<String>] = [:]
    package private(set) var error: String?
    @ObservationIgnored package var changed: () -> Void = {}
    @ObservationIgnored private let file: URL
    @ObservationIgnored private let hosts: KeptHosts

    package init(directory: URL, registrableDomain: @escaping (String) -> String?) {
        file = directory.appendingPathComponent("MemorySaverSites.json")
        hosts = KeptHosts(registrableDomain: registrableDomain)
        let stored = (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        saved = (stored?.sites ?? [:]).filter { !$0.value.isEmpty }
    }

    package func sites(of profile: ProfileID) -> [String] { saved[profile] ?? [] }

    package func keeps(_ url: URL?, in context: ContextID) -> Bool {
        guard let host = KeptHosts.host(of: url) else { return false }
        return isSaved(host, for: context.profile) || unsaved[context]?.contains { hosts.covers($0, host) } == true
    }

    package func isSaved(_ url: URL?, for profile: ProfileID) -> Bool {
        KeptHosts.host(of: url).map { isSaved($0, for: profile) } ?? false
    }

    package func entry(for url: URL?) -> String? { KeptHosts.host(of: url).map(hosts.entry(for:)) }

    @discardableResult
    package func add(_ text: String, to profile: ProfileID) -> Bool {
        guard let entry = hosts.entry(from: text) else { return false }
        insert(entry, into: profile)
        return true
    }

    package func remove(_ entry: String, from profile: ProfileID) {
        set(sites(of: profile).filter { $0 != entry }, for: profile)
    }

    package func setKept(_ isKept: Bool, _ url: URL?, in context: ContextID) {
        guard let host = KeptHosts.host(of: url) else { return }
        if context.isPrivate {
            var entries = unsaved[context] ?? []
            if isKept {
                entries.insert(hosts.entry(for: host))
            } else {
                entries = entries.filter { !hosts.covers($0, host) }
            }
            unsaved[context] = entries.isEmpty ? nil : entries
            changed()
        } else if isKept {
            insert(hosts.entry(for: host), into: context.profile)
        } else {
            set(sites(of: context.profile).filter { !hosts.covers($0, host) }, for: context.profile)
        }
    }

    package func forget(_ profile: ProfileID) {
        guard saved[profile] != nil else { return }
        set([], for: profile)
    }

    package func endPrivateSessions(where hasEnded: (ContextID) -> Bool) {
        guard unsaved.keys.contains(where: hasEnded) else { return }
        unsaved = unsaved.filter { !hasEnded($0.key) }
    }

    private func isSaved(_ host: String, for profile: ProfileID) -> Bool {
        sites(of: profile).contains { hosts.covers($0, host) }
    }

    private func insert(_ entry: String, into profile: ProfileID) {
        guard !sites(of: profile).contains(entry) else { return }
        set((sites(of: profile) + [entry]).sorted(), for: profile)
    }

    private func set(_ entries: [String], for profile: ProfileID) {
        saved[profile] = entries.isEmpty ? nil : entries
        save()
        changed()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(Stored(sites: saved)).write(to: file, options: .atomic)
            error = nil
        } catch { self.error = "Couldn’t save the sites kept active." }
    }

    private struct Stored: Codable {
        var sites: [ProfileID: [String]] = [:]
    }
}
