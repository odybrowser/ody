import Foundation
import Observation

@MainActor
@Observable
package final class AnalyticsClient {
    package enum Availability: Sendable { case available, unconfigured, doNotTrack }

    package static let sendDelay: TimeInterval = 30

    package let availability: Availability
    package private(set) var setting: AnalyticsSetting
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
        if setting == .off || doNotTrack { files.removeState() }
    }

    package var isMeasuring: Bool { availability == .available && setting == .minimal }

    package func start(_ evidence: EnrollmentEvidence) {
        guard isMeasuring, state == nil else { return }
        switch files.storedState() {
        case .value(var stored):
            stored.launched(release, at: now())
            keep(stored)
        case .missing: keep(AnalyticsState(enrolling: evidence, release: release, at: now()))
        case .unreadable: keep(AnalyticsState(enrolling: .unknown, release: release, at: now()))
        }
    }

    package func choose(_ chosen: AnalyticsSetting) {
        guard chosen != setting, files.write(chosen) || chosen == .off else { return }
        setting = chosen
        sending?.cancel()
        timer?.cancel()
        sending = nil
        timer = nil
        state = nil
        files.removeState()
        if isMeasuring { keep(AnalyticsState(enrolling: .unknown, release: release, at: now())) }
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
        if changed != state { keep(changed) }
    }

    private func keep(_ changed: AnalyticsState) {
        state = changed
        files.write(changed)
        schedule(after: Self.sendDelay)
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
