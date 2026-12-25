import Foundation
import OdyApplication
import OdyDomain

struct RehearsalReport: Encodable {
    struct Observed: Encodable {
        let context: ContextID
        let revision: Revision
        let mutations: Int
        let structural: Bool
    }

    struct Outline: Encodable {
        let space: SpaceID
        let window: WindowID
    }

    struct Entry: Encodable {
        let index: Int
        var step = ""
        var revision: Revision?
        var changes: RecordChanges?
        var structural: Bool?
        var invertible: Bool?
        var affectedOutlines: [Outline]?
        var reopened: [Reopened] = []
        var opened: [String: String]?
        var rejection: EditRejection?
        var failure: String?
        var snapshot: RehearsalSnapshot?
        var observed: [Observed] = []
    }

    var dataDirectory = AppEngine.dataDirectory.path
    var issues: [String] = []
    var audit: LegacyConversionAudit?
    var steps: [Entry] = []
    var failure: String?
}
