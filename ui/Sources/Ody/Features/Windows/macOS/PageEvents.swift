import AppKit
import ODK
import OdyAnalytics
import OdyApplication
import OdyDialogs
import OdyIdentity

@MainActor
final class PageEvents {
    var window: () -> NSWindow? = { nil }
    var show: (UUID) -> Void = { _ in }
    var noted: (UsageSignal) -> Void = { _ in }
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: WindowPages
    private let peeks: WindowPeeks
    private let closing: TabClosing
    private let placement: PagePlacement
    private let keys: KeyConsumption
    private let dialogs: WebDialogs
    private let features: WindowFeatures
    private let others: OtherWindows
    private let snapshots: ContentSnapshotClient
    private let barColors: TopBarColorClient

    init(
        records: WindowRecords, selection: WindowSelection, pages: WindowPages, peeks: WindowPeeks,
        closing: TabClosing, placement: PagePlacement, keys: KeyConsumption, dialogs: WebDialogs,
        features: WindowFeatures, others: OtherWindows, snapshots: ContentSnapshotClient,
        barColors: TopBarColorClient
    ) {
        self.records = records
        self.selection = selection
        self.pages = pages
        self.peeks = peeks
        self.closing = closing
        self.placement = placement
        self.keys = keys
        self.dialogs = dialogs
        self.features = features
        self.others = others
        self.snapshots = snapshots
        self.barColors = barColors
    }

    func received(_ event: PageEvent, from page: any Page) {
        let id = page.id
        if case .closed = event { features.find.closed(PageID(id)) }
        if case .interacted = event, isVisible(id) { noted(.activity) }
        if handled(event, from: page) { return }
        if let anchor = pages.anchor(of: id) {
            switch event {
            case .opened(let opened, let url, let disposition, let byPage):
                placement.place(
                    opened, url: url, disposition: disposition, byPage: byPage, from: ContentID(anchor.rawValue),
                    insidePeek: true)
            case .closed(let session): peeks.pageEnded(at: anchor, session: session)
            default: break
            }
            return
        }
        guard let content = pages.content(showing: id) else { return }
        switch event {
        case .opened(let opened, let url, let disposition, let byPage):
            placement.place(
                opened, url: url, disposition: disposition, byPage: byPage, from: content, insidePeek: false)
        case .closed: closing.pageEnded(content)
        default: break
        }
    }

    private func isVisible(_ page: UUID) -> Bool {
        peeks.front?.id == page || pages.content(showing: page).map(selection.presented.contains) == true
    }

    private func handled(_ event: PageEvent, from page: any Page) -> Bool {
        let id = page.id
        let requests = features.requests
        switch event {
        case .dialog(let dialog):
            if case .beforeUnload = dialog.kind, pages.runtime.isAway(PageID(id)) {
                dialog.cancel()
                return true
            }
            if case .beforeUnload = dialog.kind,
                pages.runtime.hasAnsweredForQuit(PageID(id)) || (pages.shown?.id != id && peeks.front?.id != id)
            {
                dialog.accept()
                return true
            }
            if case .beforeUnload = dialog.kind { pages.runtime.leavePromptShown(on: PageID(id)) }
            requests.ask(dialog, on: PageID(id))
            peeks.transition.restore(id)
            if let anchor = pages.anchor(of: id), records.content(ContentID(anchor.rawValue)) == nil,
                peeks.archived != anchor
            {
                peeks.library.view(.archive)
                peeks.controller.preview(ArchiveEntryID(anchor.rawValue))
            }
        case .dialogDismissed(let dialog): requests.dismissed(dialog)
        case .permissionRequest(let request): requests.permissions.ask(request, on: PageID(id))
        case .permissionRequestClosed(let request): requests.permissions.take(request)
        case .extensionRequest(let request): requests.extensions.ask(request, on: PageID(id))
        case .extensionRequestClosed(let request): requests.extensions.take(request)
        case .passwordSaveRequest(let request): features.savePrompts.ask(request, for: page.url, on: window())
        case .creditCardInfoSaveRequest(let request): features.savePrompts.ask(request, address: false, on: window())
        case .addressEntrySaveRequest(let request): features.savePrompts.ask(request, address: true, on: window())
        case .webDialog(let dialog): dialogs.show(dialog)
        case .consumedKey(let keyCode, let modifiers, let type):
            keys.consumed(keyCode: keyCode, modifiers: modifiers, type: type, by: id)
        case .findResult(let result):
            features.find.found(
                FindMatches(count: result.numberOfMatches, active: result.activeMatchOrdinal), on: PageID(id))
        case .thumbnail(let thumbnail):
            snapshots.storeSnapshot(thumbnail, of: page)
            barColors.process(thumbnail: thumbnail, ofPage: id, at: page.url)
        case .navigateExternally(let direction):
            if direction == .back { features.navigation.goBack(PageNavigationTarget(page)) }
        case .closeCancelled:
            peeks.closeCancelled(id)
            if let content = pages.content(showing: id) { selection.referrers[content] = nil }
        case .wantsActivation: if !pages.runtime.hasAnsweredForQuit(PageID(id)) { show(id) }
        case .openLinkInIncognitoWindow(let url):
            let owner = pages.content(showing: id) ?? pages.anchor(of: id).map { ContentID($0.rawValue) }
            if let profile = owner.flatMap({ records.key(of: $0) })?.context.profile {
                others.openIncognito(url, profile)
            }
        case .openLinkInLittleWindow(let url):
            noted(.feature(.littleOdy))
            others.openLittle(.internalLink(url), nil)
        default: return false
        }
        return true
    }
}
