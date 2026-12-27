import OdyDomain
import OdyIdentity

@MainActor
package protocol SidebarQueries: AnyObject {
    var shownSpace: SpaceID? { get }
    var selection: [ItemID] { get }
    func outline(of space: SpaceID) -> SidebarOutline?
    func current(in space: SpaceID) -> ContentID?
    func tab(_ content: ContentID, in space: SpaceID) -> TabRowState?
    func folder(_ folder: FolderID, in space: SpaceID) -> FolderRowState?
    func split(_ tab: TabID, in space: SpaceID) -> SplitRowState?
    func favorites(of space: SpaceID) -> FavoritesList?
    func accepts(_ payload: DropPayload, at placement: DropPlacement) -> Bool
    func joinCount(_ grab: SidebarGrab, onto row: ItemID) -> Int
}
