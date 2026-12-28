import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StoreNavigationHost: NavigationHost {
    weak var scope: WindowScope?

    var destination: (any NavigationTarget)? { scope?.front.page.map(PageNavigationTarget.init) }

    var hasAddress: Bool { scope?.front.address != nil }

    private func returnable(from page: PageID) -> (content: ContentID, opener: ContentID)? {
        guard let scope, let content = scope.pages.content(showing: page.rawValue),
            let tab = scope.records.tab(holding: content), !tab.isSplit,
            let opener = tab.contents.first?.opener, let space = scope.records.space(of: opener),
            scope.records.spaces.contains(space), scope.records.root(of: content)?.keepsAddress == false
        else { return nil }
        return (content, opener)
    }

    func canReturnToOpener(from page: PageID) -> Bool { returnable(from: page) != nil }

    func returnToOpener(from page: PageID) {
        guard let scope, let pair = returnable(from: page) else { return }
        scope.selection.referrers[pair.content] = pair.opener
        scope.closing.close(pair.content)
    }

    func open(_ address: URL) { scope?.opening.newTab(address) }

    func copyAddress(_ form: AddressCopy) {
        switch form {
        case .plain: scope?.links.copyCurrent()
        case .markdown: scope?.links.copyCurrent(asMarkdown: true)
        case .quote: scope?.links.copyCurrentAsQuote()
        }
    }

    func share(_ address: URL) {
        guard let view = scope?.window?.contentView else { return }
        let top = view.isFlipped ? view.bounds.minY : view.bounds.maxY - 1
        NSSharingServicePicker(items: [address]).show(
            relativeTo: NSRect(x: view.bounds.midX, y: top, width: 1, height: 1), of: view, preferredEdge: .minY)
    }

    func reloaded(_ page: PageID) { scope?.features.reloadNudge.reloaded(page) }

    func announceZoom(_ percent: Int, on page: PageID) {
        scope?.features.toasts.present(.zoomChanged("\(percent)%"), at: .windowContent(page.rawValue))
    }
}

extension SiteSettingsController {
    func attach(_ scope: WindowScope) {
        subject = { [weak scope] in
            guard let scope, let page = scope.front.page,
                let context = scope.selection.current.flatMap({ scope.records.key(of: $0)?.context })
            else { return nil }
            return Subject(page: page, context: scope.app.runtime.engine.context(context), id: context)
        }
        showDetails = { [weak scope] in scope?.peekActions.openSiteSettings() }
        blocking = SiteBlockingSwitch(blocker: scope.app.adBlocker, requests: scope.app.features.requests)
        previews = { [weak scope] in scope?.kind == .regular ? scope?.app.features.accounts.preferences : nil }
        keptSites = scope.app.optimizer.sites
    }
}
