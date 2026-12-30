import Foundation
import OdyAnalytics
import OdyApplication
import OdyPersistence

@MainActor
final class ContextDatabases {
    var all: [ContextDatabase]

    init(_ all: [ContextDatabase]) {
        self.all = all
    }
}

enum BrowserStorageFailure: Error {
    case transfersPending
    case unsaved
    case noBackup
}

struct StorageLaunch {
    var outcome = "opened"
    var fresh = false
    var migrated = false
    var quarantined: [ContextQuarantine] = []
    var failure: String?

    func enrollment(before build: String?) -> EnrollmentEvidence {
        EnrollmentEvidence(storage: fresh ? .fresh : migrated ? .migrated : .existing, previousBuild: build)
    }
}
