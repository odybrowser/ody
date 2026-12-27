import Foundation

@MainActor
package final class BackgroundOptimizer<Engine: LiveEngine> {
    package private(set) var policy: BackgroundPolicy
    private let coordinator: WindowCoordinator<Engine>
    private var seen: [ContentKey: Date] = [:]

    package init(coordinator: WindowCoordinator<Engine>, settings: OptimizerSettings) {
        self.coordinator = coordinator
        policy = BackgroundPolicy(settings: settings)
    }

    package var settings: OptimizerSettings {
        get { policy.settings }
        set {
            policy.settings = newValue
            if !newValue.isEnabled { releaseVotes() }
        }
    }

    package func sweep(at now: Date = .now) {
        guard settings.isEnabled else { return }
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
        for action in policy.actions(for: pages, at: now) {
            switch action {
            case .freeze(let key): policy.note(coordinator.freeze(key), to: action, at: now)
            case .discard(let key): policy.note(coordinator.discard(key), to: action, at: now)
            }
        }
    }

    private func releaseVotes() {
        for key in coordinator.liveContents { coordinator.releaseFreeze(of: key) }
    }
}
