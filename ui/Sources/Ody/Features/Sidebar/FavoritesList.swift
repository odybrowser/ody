import OdyIdentity

package struct FavoritesList: Equatable, Sendable {
    package enum Membership: Hashable, Sendable {
        case space(SpaceID)
        case profile(ProfileID)
    }

    package struct Tile: Equatable, Sendable, Identifiable {
        package let tab: TabID
        package let contents: [ContentID]

        package init(tab: TabID, contents: [ContentID]) {
            self.tab = tab
            self.contents = contents
        }

        package var id: TabID { tab }

        package var isSplit: Bool { contents.count > 1 }
    }

    package let membership: Membership
    package let profile: ProfileID
    package let tiles: [Tile]
    package let invitesFirst: Bool

    package init(membership: Membership, profile: ProfileID, tiles: [Tile], invitesFirst: Bool = false) {
        self.membership = membership
        self.profile = profile
        self.tiles = tiles
        self.invitesFirst = invitesFirst
    }

    package var order: [TabID] { tiles.map(\.tab) }
}
