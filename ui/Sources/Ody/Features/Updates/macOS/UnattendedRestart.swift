import Foundation
import OdyApplication

@MainActor
final class UnattendedRestart {
    private let updates: SoftwareUpdate
    private let facts: () async -> UnattendedRestartFacts
    private var check: Task<Void, Never>?
    private(set) var lastBlockers: [UpdateBlocker]?

    init(updates: SoftwareUpdate, facts: @escaping () async -> UnattendedRestartFacts) {
        self.updates = updates
        self.facts = facts
    }

    func userWasAway(ignoringUserIdle: Bool = false) {
        guard updates.canRestartUnattended, check == nil else { return }
        check = Task {
            defer { check = nil }
            let blockers = UpdateRelaunchPolicy.blockers(await facts(), ignoringIdle: ignoringUserIdle)
            lastBlockers = blockers
            guard blockers.isEmpty, updates.canRestartUnattended else {
                return NSLog(
                    "Ody: automatic update put off: %@", blockers.map(\.rawValue).joined(separator: ", "))
            }
            RunLoop.main.perform { [updates] in
                MainActor.assumeIsolated { updates.performUpdate(.automatic) }
            }
        }
    }
}
