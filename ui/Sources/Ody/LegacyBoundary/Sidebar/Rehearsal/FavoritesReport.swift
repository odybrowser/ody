#if DEBUG
    import Foundation
    import OdyApplication
    import OdyDomain

    struct FavoritesReport: Encodable {
        struct Tile: Encodable {
            let tab: UUID
            let contents: [UUID]
            let title: String?
            let flags: [String]
        }

        struct List: Encodable {
            let space: SpaceID
            let membership: String
            let profile: ProfileID
            let invitesFirst: Bool
            let tiles: [Tile]
        }

        struct Run: Encodable {
            let key: String
            let pages: [Int]
            let spaces: [SpaceID]
            let shows: SpaceID
            let shifts: [Double]
        }

        struct Pager: Encodable {
            let pages: [SpaceID?]
            let favoriteRuns: [Run]
            let extensionRuns: [Run]
            let lists: [List]
        }

        struct Window: Encodable {
            let window: UUID
            let isPrivate: Bool
            let shownSpace: SpaceID?
            let position: Double?
            let isPaging: Bool?
            let legacy: Pager?
            let stored: Pager?
            let pages: Int
            let lists: Int
        }

        let label: String
        let probes: [Double]
        let windows: [Window]
        let checks: [String]
    }

    extension FavoritesReport.Run {
        init<Key>(_ run: SidebarPager.Run<Key>, shown: SpaceID?, probes: [Double]) {
            key = "\(run.key)"
            pages = Array(run.pages)
            spaces = run.spaces
            shows = run.space(showing: shown)
            shifts = probes.map(run.shift)
        }
    }
#endif
