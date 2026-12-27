import OdyIdentity

package enum PeekExpansion: Equatable, Sendable {
    case adopt(space: SpaceID, besideSource: Bool)
    case recreate(space: SpaceID)
    case reveal(space: SpaceID)
    case restore(adoptingPage: Bool)

    package struct Situation: Equatable, Sendable {
        package var source: PeekAnchorage
        package var shownSpace: SpaceID
        package var routedSpace: SpaceID?
        package var sourceProfile: ProfileID?
        package var destinationProfile: ProfileID?
        package var restoredSpace: SpaceID?

        package init(
            source: PeekAnchorage, shownSpace: SpaceID, routedSpace: SpaceID? = nil, sourceProfile: ProfileID? = nil,
            destinationProfile: ProfileID? = nil, restoredSpace: SpaceID? = nil
        ) {
            self.source = source
            self.shownSpace = shownSpace
            self.routedSpace = routedSpace
            self.sourceProfile = sourceProfile
            self.destinationProfile = destinationProfile
            self.restoredSpace = restoredSpace
        }
    }

    package init(_ situation: Situation) {
        switch situation.source {
        case .archived:
            self =
                situation.restoredSpace.map { .reveal(space: $0) }
                ?? .restore(adoptingPage: situation.destinationProfile == situation.sourceProfile)
        case .content:
            let space = situation.routedSpace ?? situation.shownSpace
            self =
                situation.destinationProfile == situation.sourceProfile
                ? .adopt(space: space, besideSource: space == situation.shownSpace) : .recreate(space: space)
        }
    }
}

package enum PeekReopening: Equatable, Sendable {
    case reopen
    case keepRecord

    package init(sourceExists: Bool, hasPeek: Bool) {
        self = sourceExists && !hasPeek ? .reopen : .keepRecord
    }
}
