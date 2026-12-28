import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StorePeekHost: PeekHost {
    weak var scope: WindowScope?

    var front: PeekFront? {
        guard let scope, let page = scope.peeks.front, let anchor = scope.peeks.anchor else { return nil }
        let archived = scope.peeks.archived == anchor
        return PeekFront(
            source: archived ? .archived(ArchiveEntryID(anchor.rawValue)) : .content(ContentID(anchor.rawValue)),
            page: PageID(page.id))
    }

    var blocksExit: Bool {
        guard let scope else { return true }
        let features = scope.features
        return features.commandBar.bar != nil || features.shownDialog != nil
            || features.shownExtensionRequest != nil || scope.front.page?.fullscreenOrigin != nil
            || scope.peeks.front?.isTextFieldActive == true
    }

    var shownSpaceName: String? { scope.flatMap { $0.records.space($0.selection.shownSpace)?.name } }

    var exitBinding: PeekDismissal.ExitBinding {
        guard let binding = scope?.app.keyBindings.state.bindings["exit"], binding.shortcut != nil else {
            return .unbound
        }
        switch binding.priority {
        case .low: return .low
        case .overrideWebView: return .overridesPage
        case .promptAfterConsumedByWebView: return .promptsAfterPage
        }
    }

    var splitOffer: PeekSplitOffer? {
        guard let scope, scope.peekActions.canAddToSplit else { return nil }
        return scope.selection.presented.count > 1 ? .add : .create
    }

    func addToSplit() { scope?.peekActions.addToSplit() }

    func stopLoadingFront() -> Bool {
        guard let page = scope?.front.page, page.isLoading else { return false }
        page.stopLoading()
        return true
    }

    func situation(expanding source: PeekAnchorage) -> PeekExpansion.Situation? {
        guard let scope else { return nil }
        let records = scope.records
        let shown = scope.selection.shownSpace
        switch source {
        case .archived(let entry):
            let store = scope.app.stores.regularStores.first { $0.records.archive[id: entry] != nil }
            return PeekExpansion.Situation(
                source: source, shownSpace: shown, sourceProfile: store?.context.profile,
                destinationProfile: records.profile(of: shown))
        case .content(let content):
            let routed = scope.app.routedSpace(for: scope.peeks.page(over: content)?.url, from: shown)
            return PeekExpansion.Situation(
                source: source, shownSpace: shown, routedSpace: routed,
                sourceProfile: records.profile(of: content),
                destinationProfile: scope.app.stores.directory.context(of: routed ?? shown)?.profile
                    ?? records.profile(of: shown))
        }
    }

    func expand(_ front: PeekFront, as expansion: PeekExpansion) { scope?.peekActions.expand(front, as: expansion) }

    func close(_ front: PeekFront, animated: Bool) {
        if animated { scope?.peeks.close() } else { scope?.peeks.closeAtOnce() }
    }
}
