import Foundation
import OdyApplication

@MainActor
final class EngineOptimizer {
    let background: BackgroundOptimizer<ODKEngine>
    private let defaults: UserDefaults
    private let activity = UsageActivity()
    private var observation: NSKeyValueObservation?
    private var sweeps: Task<Void, Never>?
    private var isStarted = false

    init(runtime: PageRuntime, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        background = BackgroundOptimizer(
            coordinator: runtime, settings: OptimizerSettings(defaults), isInUse: activity.isInUse)
        activity.changed = { [background] in background.setInUse($0) }
        observation = defaults.observe(\.optimizerEnabled) { [weak self] _, _ in
            Task { @MainActor in self?.follow() }
        }
    }

    func start() {
        isStarted = true
        follow()
    }

    func stop() {
        isStarted = false
        sweeps?.cancel()
        sweeps = nil
    }

    private func follow() {
        let isEnabled = defaults.optimizerEnabled
        if !isEnabled {
            sweeps?.cancel()
            sweeps = nil
        }
        background.setEnabled(isEnabled)
        guard isStarted, isEnabled, sweeps == nil else { return }
        let interval = background.settings.interval
        sweeps = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard let self, !Task.isCancelled else { return }
                await background.sweep()
            }
        }
    }
}

extension OptimizerSettings {
    init(_ defaults: UserDefaults) {
        self.init()
        isEnabled = defaults.optimizerEnabled
        interval = defaults.seconds("optimizerInterval") ?? interval
        freezeAfter = defaults.seconds("optimizerFreezeAfter") ?? freezeAfter
        discardAfter = defaults.seconds("optimizerDiscardAfter") ?? discardAfter
        fallbackAfter = defaults.seconds("optimizerFallbackAfter") ?? fallbackAfter
        retryAfter = defaults.seconds("optimizerRetryAfter") ?? retryAfter
        if defaults.object(forKey: "optimizerKeptRecent") != nil {
            keptRecent = max(0, defaults.integer(forKey: "optimizerKeptRecent"))
        }
    }
}

extension UserDefaults {
    @objc fileprivate dynamic var optimizerEnabled: Bool { bool(forKey: OptimizerSettings.enabledKey) }

    fileprivate func seconds(_ key: String) -> TimeInterval? {
        let value = double(forKey: key)
        return value > 0 ? value : nil
    }
}
