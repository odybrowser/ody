import OdyDomain

@MainActor
final class LegacySplitPaneActions: SplitPaneActions {
    weak var model: WindowModel?

    var canAdd: Bool { model?.canAddSplitViewPane ?? false }

    func add(at index: Int?, orientation: TabLayout.Orientation) {
        model?.addSplitViewPane(at: index, orientation: orientation == .vertical ? .vertical : .horizontal)
    }

    func orientation(of split: TabID) -> TabLayout.Orientation? {
        model?.state.splitView(split.rawValue)?.layoutOrientation.tabOrientation
    }

    func panes(beside content: ContentID) -> [ContentID] {
        model?.state.presentedTabIDs(with: content.rawValue).map { ContentID($0) } ?? []
    }

    func move(_ content: ContentID, by offset: Int) { model?.moveSplitViewPane(content.rawValue, by: offset) }
    func separate(_ content: ContentID) { model?.separateFromSplitView(content.rawValue) }
    func flip(_ split: TabID) { model?.flipSplitViewLayoutOrientation(split.rawValue) }
    func close(_ content: ContentID) { model?.archivePinned(content.rawValue) }
}
