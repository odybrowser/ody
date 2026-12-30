import Foundation
import Observation

@MainActor
@Observable
package final class AnalyticsClient {
    package enum Availability: Sendable { case available, unconfigured, doNotTrack }

    package static let sendDelay: TimeInterval = 30

    package let availability: Availability
    package private(set) var setting: AnalyticsSetting
    package private(set) var unsaved: AnalyticsSetting?
    @ObservationIgnored private var state: AnalyticsState?
    @ObservationIgnored private var sending: Task<Void, Never>?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private let files: AnalyticsFiles
    @ObservationIgnored private let release: AppRelease
    @ObservationIgnored private let transport: AnalyticsTransport?
    @ObservationIgnored private let now: () -> Date

    package init(
        directory: URL, release: AppRelease, transport: AnalyticsTransport?, doNotTrack: Bool,
        now: @escaping () -> Date = Date.init
    ) {
        files = AnalyticsFiles(directory: directory)
        self.release = release
        self.transport = transport
        self.now = now
        availability = doNotTrack ? .doNotTrack : transport == nil ? .unconfigured : .available
        setting = files.setting() ?? .minimal
        if setting == .off || doNotTrack, !files.removeState(), setting == .off { unsaved = .off }
    }

    package var isMeasuring: Bool { availability == .available && setting == .minimal }

    package func start(_ evidence: EnrollmentEvidence) {
        guard isMeasuring, state == nil else { return }
        switch files.storedState() {
        case .value(var stored):
            stored.launched(release, at: now())
            commit(stored)
        case .missing: commit(AnalyticsState(enrolling: evidence, release: release, at: now()))
        case .unreadable: commit(AnalyticsState(enrolling: .unknown, release: release, at: now()))
        }
    }

    package func choose(_ chosen: AnalyticsSetting) {
        guard availability == .available, chosen != setting || unsaved != nil else { return }
        sending?.cancel()
        timer?.cancel()
        sending = nil
        timer = nil
        state = nil
        setting = .off
        switch chosen {
        case .off:
            let stored = files.write(.off)
            let removed = files.removeState()
            unsaved = stored && removed ? nil : .off
        case .minimal:
            let fresh = AnalyticsState(enrolling: .unknown, release: release, at: now())
            guard files.write(fresh), files.write(.minimal) else {
                files.write(.off)
                files.removeState()
                unsaved = .minimal
                return
            }
            unsaved = nil
            setting = .minimal
            state = fresh
            schedule(after: Self.sendDelay)
        }
    }

    package func activity(inSpace space: String, spaces: Int) {
        record { $0.activity(inSpace: space, spaces: spaces, release: release, at: now()) }
    }

    package func feature(_ feature: AnalyticsFeature) {
        record { $0.feature(feature, release: release, at: now()) }
    }

    package func spaceCreated(_ source: SpaceCreationSource) {
        record { $0.spaceCreated(source, release: release, at: now()) }
    }

    private func record(_ change: (inout AnalyticsState) -> Void) {
        guard isMeasuring, var changed = state else { return }
        change(&changed)
        if changed != state { commit(changed) }
    }

    @discardableResult
    private func commit(_ changed: AnalyticsState) -> Bool {
        guard files.write(changed) else { return false }
        state = changed
        schedule(after: Self.sendDelay)
        return true
    }

    private func schedule(after delay: TimeInterval) {
        guard timer == nil, sending == nil, let state, !state.queue.isEmpty else { return }
        let wait = max(delay, state.wait(at: now()))
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            timer = nil
            send()
        }
    }

    private func send() {
        guard isMeasuring, sending == nil, var pending = state, let transport else { return }
        pending.roll(to: now())
        if pending != state {
            state = pending
            files.write(pending)
        }
        let batch = pending.batch
        let installation = pending.installation
        guard !batch.isEmpty,
            let body = try? JSONEncoder().encode(AnalyticsUpload(installation: installation, events: batch))
        else { return }
        sending = Task { [weak self] in
            let delivery = await transport(body)
            guard !Task.isCancelled, let self else { return }
            sending = nil
            settle(batch.map(\.id), from: installation, delivery)
        }
    }

    private func settle(_ sent: [UUID], from installation: UUID, _ delivery: AnalyticsDelivery) {
        guard isMeasuring, var settled = state, settled.installation == installation else { return }
        settled.settle(sent, delivery, at: now())
        state = settled
        files.write(settled)
        schedule(after: 1)
    }
}
