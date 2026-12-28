import Foundation

@MainActor
package final class BackgroundOptimizer<Engine: LiveEngine> {
    package private(set) var policy: BackgroundPolicy
    private let coordinator: WindowCoordinator<Engine>
    private var clock: UsageClock
    private var uses: [ContentKey: PageUse] = [:]
    private var isSweeping = false
    private var run = 0

    private struct PageUse {
        var at: Date
        var reading: TimeInterval
    }

    package init(
        coordinator: WindowCoordinator<Engine>, settings: OptimizerSettings, isInUse: Bool, at now: Date = .now
    ) {
        self.coordinator = coordinator
        policy = BackgroundPolicy(settings: settings)
        clock = UsageClock(isRunning: isInUse, at: now)
    }

    package var settings: OptimizerSettings { policy.settings }

    package func setEnabled(_ isEnabled: Bool, at now: Date = .now) {
        guard isEnabled != settings.isEnabled else { return }
        run += 1
        policy = BackgroundPolicy(settings: settings.enabled(isEnabled))
        clock.advance(to: now, longestStep: settings.longestStep)
        uses = [:]
        for key in coordinator.liveContents {
            if isEnabled {
                uses[key] = PageUse(at: now, reading: clock.reading)
            } else {
                coordinator.releaseFreeze(of: key)
            }
        }
    }

    package func setInUse(_ isInUse: Bool, at now: Date = .now) {
        clock.set(isInUse, at: now, longestStep: settings.longestStep)
        guard settings.isEnabled else { return }
        for key in coordinator.liveContents where coordinator.isPresented(key) {
            uses[key] = PageUse(at: now, reading: clock.reading)
        }
    }

    package func keptSitesChanged() {
        for key in coordinator.liveContents where coordinator.isKeptActive(key) { coordinator.releaseFreeze(of: key) }
    }

    package func sweep(at now: Date = .now) async {
        guard settings.isEnabled, !isSweeping else { return }
        isSweeping = true
        defer { isSweeping = false }
        let run = run
        clock.advance(to: now, longestStep: settings.longestStep)
        let keys = coordinator.liveContents
        let live = Set(keys)
        uses = uses.filter { live.contains($0.key) }
        policy.keep(live)
        let wanted = coordinator.wantedAt
        let pages = keys.map { page($0, wanted: wanted[$0], at: now) }
        for action in policy.actions(for: pages, at: now) {
            guard run == self.run, !Task.isCancelled else { return }
            guard coordinator.wantedAt[action.key] == wanted[action.key], !coordinator.isKeptActive(action.key)
            else { continue }
            let answer =
                switch action {
                case .freeze(let key): await coordinator.freeze(key)
                case .discard(let key): await coordinator.discard(key)
                }
            guard run == self.run else { return coordinator.releaseFreeze(of: action.key) }
            if !answer.names(.keptActive) { policy.note(answer, to: action, at: now) }
        }
    }

    private func page(_ key: ContentKey, wanted: Date?, at now: Date) -> BackgroundPage {
        let isPresented = coordinator.isPresented(key)
        let isKept = coordinator.isKeptActive(key)
        var use = uses[key] ?? PageUse(at: wanted ?? now, reading: clock.reading)
        if isPresented {
            use = PageUse(at: now, reading: clock.reading)
        } else if let wanted, wanted > use.at {
            use = PageUse(at: wanted, reading: clock.reading)
        }
        uses[key] = use
        if isKept { coordinator.releaseFreeze(of: key) }
        return BackgroundPage(
            key: key, lifecycle: coordinator.lifecycle(of: key) ?? .active, isPresented: isPresented, isKept: isKept,
            holdsFreezeVote: coordinator.holdsFreezeVote(key), usedAt: use.at, usage: clock.reading - use.reading)
    }
}

extension OptimizerSettings {
    fileprivate func enabled(_ isEnabled: Bool) -> OptimizerSettings {
        var settings = self
        settings.isEnabled = isEnabled
        return settings
    }
}
