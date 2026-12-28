import OdyIdentity

package struct SpaceDestination: Equatable, Sendable, Identifiable {
    package let space: SpaceID
    package let name: String
    package let isAllowed: Bool

    package init(space: SpaceID, name: String, isAllowed: Bool = true) {
        self.space = space
        self.name = name
        self.isAllowed = isAllowed
    }

    package var id: SpaceID { space }
}
