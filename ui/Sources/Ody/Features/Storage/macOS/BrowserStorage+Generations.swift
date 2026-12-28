import Foundation
import OdyPersistence

extension BrowserStorage {
    func settleSupersededGenerations() {
        guard generation.quarantined.isEmpty, transfers.unresolved.isEmpty, !coordinator.isFrozen,
            SupersededGenerations.hasWork(in: layout)
        else { return }
        let generations = SupersededGenerations(layout: layout)
        Task.detached(priority: .utility) {
            let report = generations.settle()
            guard report.changed else { return }
            NSLog(
                "Ody: superseded generations: %ld removed, %ld set aside, %ld returned.", report.removed.count,
                report.setAside.count, report.returned.count)
        }
    }
}
