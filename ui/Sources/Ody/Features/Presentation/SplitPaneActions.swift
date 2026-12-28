import OdyDomain
import OdyIdentity

@MainActor
package protocol SplitPaneActions: AnyObject {
    var canAdd: Bool { get }

    func add(at index: Int?, orientation: TabLayout.Orientation)
    func orientation(of split: TabID) -> TabLayout.Orientation?
    func panes(beside content: ContentID) -> [ContentID]
    func move(_ content: ContentID, by offset: Int)
    func separate(_ content: ContentID)
    func flip(_ split: TabID)
    func close(_ content: ContentID)
}
