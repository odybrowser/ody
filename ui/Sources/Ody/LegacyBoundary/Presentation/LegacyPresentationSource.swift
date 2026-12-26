import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacyPresentationSource: PresentationSource {
    weak var model: WindowModel?

    func tab(_ id: TabID) -> PresentedTab? {
        model?.presentedTab(id.rawValue)
    }

    func tab(showing content: ContentID) -> PresentedTab? {
        guard let model, model.state.tree.tab(content.rawValue) != nil else { return nil }
        return model.presentedTab(model.state.splitViewID(containing: content.rawValue) ?? content.rawValue)
    }

    func availability(of content: ContentID, in context: ContextID) -> PaneAvailability {
        model?.paneAvailability(of: content.rawValue) ?? .unloaded
    }

    func commit(_ layout: TabLayout, of tab: PresentedTab) -> Bool {
        let proportions = Dictionary(
            uniqueKeysWithValues: layout.proportions.map { ($0.key.rawValue, CGFloat($0.value)) })
        return model?.commitPaneProportions(proportions, of: tab.id.rawValue) ?? false
    }
}
