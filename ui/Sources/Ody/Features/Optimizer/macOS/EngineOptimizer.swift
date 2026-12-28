import Foundation
import OdyApplication

@MainActor
final class EngineOptimizer {
    let background: BackgroundOptimizer<ODKEngine>
    private var sweeps: Task<Void, Never>?

    init(runtime: PageRuntime, defaults: UserDefaults = .standard) {
        background = BackgroundOptimizer(coordinator: runtime, settings: OptimizerSettings(defaults))
    }

    func start() {
        guard background.settings.isEnabled, sweeps == nil else { return }
        let interval = background.settings.interval
        sweeps = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(interval))
                guard let self, !Task.isCancelled else { return }
                await background.sweep()
            }
        }
    }

    func stop() {
        sweeps?.cancel()
        sweeps = nil
    }
}

extension OptimizerSettings {
    init(_ defaults: UserDefaults) {
        self.init()
        isEnabled = defaults.bool(forKey: "optimizerEnabled")
        interval = defaults.seconds("optimizerInterval") ?? interval
        freezeAfter = defaults.seconds("optimizerFreezeAfter") ?? freezeAfter
        discardAfter = defaults.seconds("optimizerDiscardAfter") ?? discardAfter
        retryAfter = defaults.seconds("optimizerRetryAfter") ?? retryAfter
        if defaults.object(forKey: "optimizerKeptRecent") != nil {
            keptRecent = max(0, defaults.integer(forKey: "optimizerKeptRecent"))
        }
    }
}

extension UserDefaults {
    fileprivate func seconds(_ key: String) -> TimeInterval? {
        let value = double(forKey: key)
        return value > 0 ? value : nil
    }
}
