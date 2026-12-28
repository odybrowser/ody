import Foundation

@MainActor
package final class BackgroundOptimizer<Engine: LiveEngine> {
    package private(set) var policy: BackgroundPolicy
    private let coordinator: WindowCoordinator<Engine>
    private var seen: [ContentKey: Date] = [:]
    private var isSweeping = false
    private var run = 0

    package init(coordinator: WindowCoordinator<Engine>, settings: OptimizerSettings) {
        self.coordinator = coordinator
        policy = BackgroundPolicy(settings: settings)
    }

    package var settings: OptimizerSettings { policy.settings }

    package func setEnabled(_ isEnabled: Bool, at now: Date = .now) {
        guard isEnabled != settings.isEnabled else { return }
        run += 1
        policy = BackgroundPolicy(settings: settings.enabled(isEnabled))
        seen = [:]
        for key in coordinator.liveContents {
            if isEnabled {
                seen[key] = now
            } else {
                coordinator.releaseFreeze(of: key)
            }
        }
    }

    package func sweep(at now: Date = .now) async {
        guard settings.isEnabled, !isSweeping else { return }
        isSweeping = true
        defer { isSweeping = false }
        let run = run
        let keys = coordinator.liveContents
        let live = Set(keys)
        seen = seen.filter { live.contains($0.key) }
        policy.keep(live)
        let pages = keys.map { key in
            let isPresented = coordinator.isPresented(key)
            let wanted = coordinator.wantedAt[key]
            if isPresented {
                seen[key] = now
            } else if seen[key] == nil {
                seen[key] = wanted ?? now
            }
            return BackgroundPage(
                key: key, lifecycle: coordinator.lifecycle(of: key) ?? .active, isPresented: isPresented,
                holdsFreezeVote: coordinator.holdsFreezeVote(key),
                idleSince: max(seen[key] ?? now, wanted ?? .distantPast))
        }
        let wanted = coordinator.wantedAt
        for action in policy.actions(for: pages, at: now) {
            guard run == self.run, !Task.isCancelled else { return }
            guard coordinator.wantedAt[action.key] == wanted[action.key] else { continue }
            let answer =
                switch action {
                case .freeze(let key): await coordinator.freeze(key)
                case .discard(let key): await coordinator.discard(key)
                }
            guard run == self.run else { return coordinator.releaseFreeze(of: action.key) }
            policy.note(answer, to: action, at: now)
        }
    }
}

extension OptimizerSettings {
    fileprivate func enabled(_ isEnabled: Bool) -> OptimizerSettings {
        var settings = self
        settings.isEnabled = isEnabled
        return settings
    }
}
