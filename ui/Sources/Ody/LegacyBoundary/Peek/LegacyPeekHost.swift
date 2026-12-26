import Foundation
import OdyApplication
import OdyDomain

@MainActor
final class LegacyPeekHost: PeekHost {
    weak var model: WindowModel?

    var front: PeekFront? {
        guard let model, let page = model.peek, let owner = model.peekOwnerID else { return nil }
        let archived = model.features.peek.archived?.rawValue == owner
        return PeekFront(
            source: archived ? .archived(ArchiveEntryID(owner)) : .content(ContentID(owner)), page: PageID(page.id))
    }

    var blocksExit: Bool {
        guard let model else { return true }
        return model.features.commandBar.bar != nil || model.dialog != nil || model.extensionRequest != nil
            || model.frontPage?.fullscreenOrigin != nil || model.peek?.isTextFieldActive == true
    }

    var shownSpaceName: String? { model?.space?.name }

    var exitBinding: PeekDismissal.ExitBinding {
        guard let binding = model?.keyBindings.state.bindings["exit"], binding.shortcut != nil else { return .unbound }
        switch binding.priority {
        case .low: return .low
        case .overrideWebView: return .overridesPage
        case .promptAfterConsumedByWebView: return .promptsAfterPage
        }
    }

    var splitOffer: PeekSplitOffer? {
        guard let model, model.canAddPeekToSplitView else { return nil }
        return model.presentedTabIDs.count > 1 ? .add : .create
    }

    func addToSplit() { model?.addPeekToSplitView() }

    func stopLoadingFront() -> Bool {
        guard let page = model?.frontPage, page.isLoading else { return false }
        page.stopLoading()
        return true
    }

    func situation(expanding source: PeekAnchorage) -> PeekExpansion.Situation? {
        guard let model else { return nil }
        let shown = SpaceID(model.selectedSpaceID)
        switch source {
        case .archived(let entry):
            let recorded = model.state.archive.first { $0.id == entry.rawValue }?.spaceID
            let previewed = recorded.flatMap { model.state.space($0) } ?? model.space
            return PeekExpansion.Situation(
                source: source, shownSpace: shown,
                sourceProfile: previewed.map { ProfileID($0.profileID) },
                destinationProfile: model.space.map { ProfileID($0.profileID) },
                restoredSpace: model.state.space(containing: entry.rawValue).map { SpaceID($0.id) })
        case .content(let content):
            let routed = model.routedSpace(forPeekAt: content.rawValue)
            let destination = routed ?? model.selectedSpaceID
            return PeekExpansion.Situation(
                source: source, shownSpace: shown, routedSpace: routed.map { SpaceID($0) },
                sourceProfile: model.profile(containing: content.rawValue).map { ProfileID($0.id) },
                destinationProfile: model.state.space(destination).map { ProfileID($0.profileID) })
        }
    }

    func expand(_ front: PeekFront, as expansion: PeekExpansion) {
        model?.expandPeek(front, as: expansion)
    }

    func close(_ front: PeekFront, animated: Bool) {
        if animated { model?.closePeek() } else { model?.closePeekAtOnce() }
    }
}
