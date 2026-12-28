import OdyIdentity

@MainActor
package protocol SpaceCommandHost: AnyObject {
    var shownSpace: SpaceID? { get }
    var windowSpaces: [SpaceID] { get }
    var showsSpaceManager: Bool { get }
    var changesProfiles: Bool { get }
    func canDelete(_ space: SpaceID) -> Bool
    func showSpace(at index: Int)
    func showAdjacentSpace(_ offset: Int)
    func setSpaceManagerShown(_ shown: Bool)
    func askName(of space: SpaceID)
    func askProfile(of space: SpaceID)
    func askNewProfile(for space: SpaceID)
    func confirmProfile(_ profile: ProfileID, of space: SpaceID)
    func export(_ space: SpaceID, into destination: SpaceID)
    func confirmDeletion(of space: SpaceID)
}
