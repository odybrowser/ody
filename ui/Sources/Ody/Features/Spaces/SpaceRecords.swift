import OdyDomain
import OdyIdentity

@MainActor
package protocol SpaceRecords: AnyObject {
    var spaces: [SpaceEntry] { get }
    func space(_ id: SpaceID) -> SpaceEntry?
    func holds(_ profile: ProfileID) -> Bool
    func add(name: String, profile: ProfileID, icon: String?, theme: WindowTheme?, after: SpaceID?) -> SpaceID?
    func rename(_ space: SpaceID, to name: String)
    func setIcon(_ icon: String?, for space: SpaceID)
    func setTheme(_ theme: WindowTheme?, for space: SpaceID)
    func move(_ space: SpaceID, to index: Int)
}
