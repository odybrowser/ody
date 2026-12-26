import OdyDomain

package enum SpaceCommand: Hashable, Sendable, Codable {
    case new, rename, editTheme, changeProfile, newProfile, next, previous, toggleManager, manage
    case show(Int)
    case setProfile(ProfileID, of: SpaceID)
    case newProfileFor(SpaceID)
    case export(SpaceID, into: SpaceID)
    case delete(SpaceID)
    case renameSpace(SpaceID)
    case editThemeOf(SpaceID)
}
