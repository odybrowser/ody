import OdyApplication
import OdyDomain

@MainActor
package protocol SpaceEditorHost: AnyObject {
    var editsSpaces: Bool { get }
    var shownSpace: SpaceID? { get }
    func leaveForSpaceCreation()
    func spaceCreationChanged()
    func show(_ space: SpaceID)
    func move(_ items: [ItemID], to space: SpaceID)
}
