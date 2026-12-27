import OdyDomain
import OdyIdentity

package struct PaneProposal: Equatable, Sendable {
    package enum Target: Equatable, Sendable {
        case replace(Int)
        case insert(Int)
    }

    package var target: Target
    package var orientation: TabLayout.Orientation

    package init(target: Target, orientation: TabLayout.Orientation) {
        self.target = target
        self.orientation = orientation
    }
}

package struct PendingPane: Equatable, Sendable {
    package var index: Int
    package var orientation: TabLayout.Orientation

    package init(index: Int, orientation: TabLayout.Orientation) {
        self.index = index
        self.orientation = orientation
    }
}

package enum PaneSlot: Hashable, Sendable, Identifiable {
    package enum ID: Hashable, Sendable {
        case pane(PaneID)
        case pending
        case proposal
    }

    case pane(PresentedPane)
    case pending
    case proposal

    package var id: ID {
        switch self {
        case .pane(let pane): .pane(pane.id)
        case .pending: .pending
        case .proposal: .proposal
        }
    }

    package var pane: PresentedPane? {
        if case .pane(let pane) = self { pane } else { nil }
    }
}
