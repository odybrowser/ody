package enum QuitPhase: String, Sendable, Codable {
    case idle
    case deciding
    case flushing
    case asking
    case finalizing
    case committed
}

package enum QuitFailure: String, Sendable, Codable {
    case beforeLeaveChecks
    case afterLeaveApproval
}

package enum QuitRecovery: Sendable {
    case retry
    case stay
}

@MainActor
package struct QuitDependencies {
    package var quitRequested: () -> Void
    package var confirmsCancellingDownloads: () async -> Bool
    package var flush: () -> Bool
    package var askToLeave: () async -> Bool
    package var leaveCoversEveryPage: () -> Bool
    package var stayed: () -> Void
    package var captureFinalState: () -> Void
    package var discardFinalState: () -> Void
    package var resolve: (QuitFailure) async -> QuitRecovery
    package var cancelLeave: () -> Void
    package var commit: () -> Void

    package init(
        quitRequested: @escaping () -> Void, confirmsCancellingDownloads: @escaping () async -> Bool,
        flush: @escaping () -> Bool, askToLeave: @escaping () async -> Bool,
        leaveCoversEveryPage: @escaping () -> Bool, stayed: @escaping () -> Void,
        captureFinalState: @escaping () -> Void, discardFinalState: @escaping () -> Void,
        resolve: @escaping (QuitFailure) async -> QuitRecovery, cancelLeave: @escaping () -> Void,
        commit: @escaping () -> Void
    ) {
        self.quitRequested = quitRequested
        self.confirmsCancellingDownloads = confirmsCancellingDownloads
        self.flush = flush
        self.askToLeave = askToLeave
        self.leaveCoversEveryPage = leaveCoversEveryPage
        self.stayed = stayed
        self.captureFinalState = captureFinalState
        self.discardFinalState = discardFinalState
        self.resolve = resolve
        self.cancelLeave = cancelLeave
        self.commit = commit
    }
}

@MainActor
package final class QuitCoordinator {
    package private(set) var phase: QuitPhase = .idle
    package private(set) var attempts = 0
    package private(set) var leaveChecks = 0
    package private(set) var failures: [QuitFailure] = []
    private let dependencies: QuitDependencies

    package init(dependencies: QuitDependencies) {
        self.dependencies = dependencies
    }

    package var isActive: Bool { phase != .idle }

    package func request() async -> Bool? {
        guard phase == .idle else { return nil }
        attempts += 1
        phase = .deciding
        dependencies.quitRequested()
        guard await dependencies.confirmsCancellingDownloads() else { return stay() }
        phase = .flushing
        guard await writes(dependencies.flush, or: .beforeLeaveChecks) else { return stay() }
        repeat {
            phase = .asking
            leaveChecks += 1
            guard await dependencies.askToLeave() else { return stay() }
            phase = .finalizing
            dependencies.captureFinalState()
            guard await writes(dependencies.flush, or: .afterLeaveApproval) else {
                dependencies.discardFinalState()
                dependencies.cancelLeave()
                return stay()
            }
        } while !approvalHolds()
        phase = .committed
        dependencies.commit()
        return true
    }

    private func approvalHolds() -> Bool {
        if dependencies.leaveCoversEveryPage() { return true }
        dependencies.discardFinalState()
        return false
    }

    private func writes(_ write: () -> Bool, or failure: QuitFailure) async -> Bool {
        while !write() {
            failures.append(failure)
            guard await dependencies.resolve(failure) == .retry else { return false }
        }
        return true
    }

    private func stay() -> Bool {
        phase = .idle
        dependencies.stayed()
        return false
    }
}
