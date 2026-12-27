import Foundation
import OdyApplication
import OdyDomain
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
    var quarantined: [ContextQuarantine] = []
    var failure: String?
}
