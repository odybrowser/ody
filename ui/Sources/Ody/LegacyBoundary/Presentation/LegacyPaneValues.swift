import OdyApplication
import OdyDomain

extension SidebarSplitViewData.LayoutOrientation {
    init(_ orientation: TabLayout.Orientation) {
        self = orientation == .vertical ? .vertical : .horizontal
    }

    var tabOrientation: TabLayout.Orientation {
        self == .vertical ? .vertical : .horizontal
    }
}

extension SplitViewDropTarget {
    init(_ proposal: PaneProposal) {
        let target: Target =
            switch proposal.target {
            case .replace(let index): .replaceContent(index)
            case .insert(let index): .insertContent(index)
            }
        self.init(target: target, layoutOrientation: SidebarSplitViewData.LayoutOrientation(proposal.orientation))
    }

    var proposal: PaneProposal {
        let target: PaneProposal.Target =
            switch target {
            case .replaceContent(let index): .replace(index)
            case .insertContent(let index): .insert(index)
            }
        return PaneProposal(target: target, orientation: layoutOrientation.tabOrientation)
    }
}
