import Foundation
import Observation

@MainActor
@Observable
package final class AdBlocker {
    package private(set) var isEnabled: Bool
    package private(set) var selectedLists: Set<String>
    package private(set) var excludedHosts: Set<String>
    package private(set) var isApplying = false
    package private(set) var isDownloading = false
    package var error: String? { settingsError ?? applyError ?? updateError }

    private var settingsError: String?
    private var applyError: String?
    private var updateError: String?

    @ObservationIgnored private let settingsURL: URL
    @ObservationIgnored private let cache: BlockListCache
    @ObservationIgnored private let engine: any BlockListEngine
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var revision = 0

    package init(directory: URL, engine: any BlockListEngine) {
        settingsURL = directory.appendingPathComponent("AdBlockSettings.json")
        let settings =
            (try? Data(contentsOf: settingsURL)).flatMap { try? JSONDecoder().decode(Settings.self, from: $0) }
            ?? Settings()
        isEnabled = settings.enabled
        selectedLists = settings.lists
        excludedHosts = settings.excludedHosts
        cache = BlockListCache(directory: directory)
        self.engine = engine
    }

    package func start() {
        engine.setAdBlockExcludedHosts(Array(excludedHosts))
        apply()
    }

    package func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        isEnabled = enabled
        changed()
    }

    package func isOn(_ toggle: BlockListToggle) -> Bool {
        isEnabled && !selectedLists.isDisjoint(with: BlockListCatalogue.ids(in: toggle.categories))
    }

    package func set(_ toggle: BlockListToggle, on: Bool) {
        if on {
            selectedLists.formUnion(BlockListCatalogue.ids(in: [toggle.enabling]))
        } else {
            selectedLists.subtract(BlockListCatalogue.ids(in: toggle.categories))
        }
        changed()
    }

    package func setList(_ id: String, enabled: Bool) {
        guard BlockListCatalogue.feeds.contains(where: { $0.id == id }) else { return }
        if enabled { selectedLists.insert(id) } else { selectedLists.remove(id) }
        changed()
    }

    package func isExcluded(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased() else { return false }
        return excludedHosts.contains(host)
    }

    package func setExcluded(_ excluded: Bool, for url: URL) {
        guard let host = url.host()?.lowercased(), ["http", "https"].contains(url.scheme ?? "") else { return }
        if excluded { excludedHosts.insert(host) } else { excludedHosts.remove(host) }
        engine.setAdBlockExcludedHosts(Array(excludedHosts))
        save()
    }

    private func changed() {
        revision += 1
        save()
        apply()
    }

    private func apply() {
        updates?.cancel()
        updates = Task { [weak self] in
            guard let self else { return }
            await applyRules()
            guard !Task.isCancelled else { return }
            scheduleUpdates()
        }
    }

    private func applyRules() async {
        let current = revision
        isApplying = true
        let texts = isEnabled ? await cache.contents(for: selectedLists) : []
        guard current == revision, !Task.isCancelled else { return }
        let success = await engine.setBlockLists(texts)
        guard current == revision, !Task.isCancelled else { return }
        isApplying = false
        applyError = success ? nil : "Couldn’t apply ad-blocking rules."
    }

    private func scheduleUpdates() {
        updates?.cancel()
        isDownloading = false
        guard isEnabled else { return }
        updates = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let current = revision
                isDownloading = await cache.isMissing(selectedLists)
                let result = await cache.refresh(selectedLists)
                let missing = await cache.isMissing(selectedLists)
                guard !Task.isCancelled, current == revision else { return }
                isDownloading = false
                if result.changed { await applyRules() }
                updateError =
                    !result.failed
                    ? nil
                    : missing ? "Couldn’t download filters." : "Couldn’t update filters. Saved rules are still in use."
                do { try await Task.sleep(for: .seconds(3600)) } catch { return }
            }
        }
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(
                at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let settings = Settings(enabled: isEnabled, lists: selectedLists, excludedHosts: excludedHosts)
            try JSONEncoder().encode(settings).write(to: settingsURL, options: .atomic)
            settingsError = nil
        } catch { settingsError = "Couldn’t save ad-blocker settings." }
    }

    private struct Settings: Codable {
        var enabled = false
        var lists = BlockListCatalogue.ids(in: [.generic, .privacy])
        var excludedHosts: Set<String> = []
    }
}
