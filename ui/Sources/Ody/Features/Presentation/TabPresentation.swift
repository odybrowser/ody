import OdyDomain
import OdyIdentity

package struct TabPresentation: Equatable, Sendable, Codable {
    package let tab: TabID
    package let context: ContextID
    package let panes: [PresentedPane]
    package let focused: PaneID?
    package let orientation: TabLayout.Orientation
    package let isPreviewing: Bool
    package let generation: UInt64

    package var isSplit: Bool { panes.count > 1 }
    package var contents: [ContentID] { panes.map(\.content) }
    package var shares: [Double] { panes.map(\.share) }
    package var focusedPane: PresentedPane? { panes.first { $0.id == focused } }
    package var focusedContent: ContentID? { focusedPane?.content }

    package func pane(showing content: ContentID) -> PresentedPane? {
        panes.first { $0.content == content }
    }

    package func pane(_ id: PaneID) -> PresentedPane? {
        panes.first { $0.id == id }
    }

    package func hasSameStructure(as other: TabPresentation?) -> Bool {
        guard let other else { return false }
        return tab == other.tab && context == other.context && focused == other.focused
            && panes.map(\.id) == other.panes.map(\.id)
            && panes.map(\.availability) == other.panes.map(\.availability)
    }
}
