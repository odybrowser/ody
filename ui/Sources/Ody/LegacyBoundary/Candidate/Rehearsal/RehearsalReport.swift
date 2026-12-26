#if DEBUG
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

        struct PrivateReopened: Encodable {
            let restored: Int
            let contents: Int
            let alreadyOpen: Int
            let kept: Int
            let handles: Int
            let focused: Bool
            let revision: Revision?
        }

        struct Closing: Encodable {
            let closed: Int
            let kept: Int
            let released: Int
            let busy: Int
            let handleCount: Int
            let handles: [Int32]?
            let failure: String?
        }

        struct Entry: Encodable {
            let index: Int
            var step = ""
            var revision: Revision?
            var changes: RecordChanges?
            var mutations: Int?
            var structural: Bool?
            var invertible: Bool?
            var affectedOutlines: [Outline]?
            var reopened: [Reopened] = []
            var privateReopened: [PrivateReopened] = []
            var opened: [String: String]?
            var bound: [String: String]?
            var privateBound: Int?
            var runtime: RuntimeReport?
            var storage: StorageReport?
            var presentation: PresentationReport?
            var sidebar: SidebarReport?
            var favorites: FavoritesReport?
            var drag: DragReport?
            var features: FeatureReport?
            var notes: [String: String]?
            var engine: [String: String]?
            var rejection: EditRejection?
            var failure: String?
            var snapshot: RehearsalSnapshot?
            var observed: [Observed] = []
            var directoryChanges = 0
            var closings: [Closing] = []
        }

        var dataDirectory = AppEngine.dataDirectory.path
        var launch: CandidateStorageLaunch?
        var steps: [Entry] = []
        var failure: String?
        var ending: String?
        var final: RuntimeReport?
    }
#endif
