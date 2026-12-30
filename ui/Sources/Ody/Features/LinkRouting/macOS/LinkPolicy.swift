import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLinkRouting

@MainActor
final class LinkPolicy {
    struct Route {
        let space: SpaceID
        let inOwnContext: Bool
    }

    var router: () -> LinkRouter
    var peeksOnShiftClick: () -> Bool = { true }
    var openRouted: (URL, SpaceID, Bool, PageID?) -> Void = { _, _, _, _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: WindowPages
    private let front: WindowFront
    private let saving: PageSaving
    private let locks: PageLocks

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, front: WindowFront,
        saving: PageSaving, locks: PageLocks, router: @escaping () -> LinkRouter
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.front = front
        self.saving = saving
        self.locks = locks
        self.router = router
    }

    var allowsShiftClickToPeek: Bool { peeksOnShiftClick() && records.kind != .little }

    func decide(
        for page: UUID, to url: URL, disposition: OpenDisposition?, consumedUserActivation: Bool
    ) -> NavigationPolicy {
        if disposition != nil, !front.isInSight(page) {
            guard consumedUserActivation else { return .ignore }
            guard disposition == .foregroundTab, let content = pages.content(showing: page) else { return .navigate }
            return routed(url, from: content, background: true, inSight: false) ?? .navigate
        }
        let little = records.kind == .little
        switch disposition {
        case .backgroundTab:
            let policy = backgroundPolicy
            guard policy == .navigate, !little, !NSEvent.modifierFlags.contains(.option),
                let content = pages.content(showing: page)
            else { return policy }
            return routed(url, from: content, background: true) ?? .navigate
        case .splitView: return little ? .navigate : .splitView
        case .foregroundTab:
            guard let content = pages.content(showing: page) else { return .navigate }
            return routed(url, from: content, background: false) ?? .navigate
        case nil:
            guard let content = pages.content(showing: page) else { return .navigate }
            if little { return littlePolicy(for: url) }
            if let policy = routed(url, from: content, background: false) { return policy }
            return route(for: url, from: content) == nil ? navigation(for: content, to: url) : .newPage
        case .newWindow, .popup: return .navigate
        }
    }

    func navigation(for content: ContentID, to target: URL) -> NavigationPolicy {
        guard records.keepsAddress(content), !records.isInSplit(content),
            let saved = records.content(content)?.address
        else { return .navigate }
        if opensInAnotherApp(target) { return .navigate }
        let page = pages.contents[content]
        if let page {
            saving.updateLock(of: page, for: content)
            if locks.isUnlocked(PageID(page.id)) { return .navigate }
        }
        let current = page?.committedURL ?? saved
        if target.host == current.host || target.host == saved.host { return .navigate }
        return target.isKnownAuthFlowURL(from: current) ? .navigate : .newPage
    }

    func routesToLittle(_ url: URL, from content: ContentID) -> Bool {
        asksRoute(for: url, from: content) && router().opensPageLinkInLittle(url)
    }

    func route(for url: URL, from content: ContentID, inSight: Bool = true) -> Route? {
        guard asksRoute(for: url, from: content), !router().opensPageLinkInLittle(url),
            let space = otherSpace(for: url, from: inSight ? nil : records.space(of: content))
        else { return nil }
        return Route(space: space, inOwnContext: records.context(of: space) == records.key(of: content)?.context)
    }

    func opensInAnotherApp(_ url: URL) -> Bool {
        guard let scheme = url.scheme, !["http", "https", "file"].contains(scheme) else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: url) != nil
    }

    private var backgroundPolicy: NavigationPolicy {
        let held = NSEvent.modifierFlags.intersection([.option, .command, .shift, .control])
        return held.isSuperset(of: [.command, .option]) && records.kind != .incognito
            && LittleBrowserPreferences.opensOnOptionCommandClick ? .littleWindow : .navigate
    }

    private func otherSpace(for url: URL, from space: SpaceID? = nil) -> SpaceID? {
        let shared = Set(records.stores.directory.references.map(\.space.rawValue))
        return router().otherSpace(for: url, from: (space ?? selection.shownSpace).rawValue) { shared.contains($0) }
            .map { SpaceID($0) }
    }

    private func littlePolicy(for url: URL) -> NavigationPolicy {
        if opensInAnotherApp(url) { return .navigate }
        if router().opensPageLinkInLittle(url) { return .littleWindow }
        return otherSpace(for: url) == nil ? .navigate : .newPage
    }

    private func routed(
        _ url: URL, from content: ContentID, background: Bool, inSight: Bool = true
    ) -> NavigationPolicy? {
        if inSight, routesToLittle(url, from: content) { return .littleWindow }
        guard let route = route(for: url, from: content, inSight: inSight), !route.inOwnContext else { return nil }
        let opener = inSight ? pages.contents[content].map { PageID($0.id) } : nil
        Task { [weak self] in self?.openRouted(url, route.space, background, opener) }
        return .ignore
    }

    private func asksRoute(for url: URL, from content: ContentID) -> Bool {
        guard records.kind == .regular || records.kind == .standalone else { return false }
        let asksItsRules = records.keepsAddress(content) && !records.isInSplit(content)
        return asksItsRules ? navigation(for: content, to: url) == .newPage : !opensInAnotherApp(url)
    }
}
