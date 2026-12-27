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

struct StorageLaunch: Codable {
    var outcome = "opened"
    var generation: UUID?
    var origin: String?
    var imported = false
    var fresh = false
    var audit: LegacyImportAudit?
    var accounting: [String: [String: Int]]?
    var issues: [String] = []
    var quarantined: [ContextQuarantine] = []
    var droppedReferences = 0
    var addedReferences = 0
    var seededSpace = false
    var backup: String?
    var recovered: [TransferResolution] = []
    var failure: String?
}
