import AppKit
import Foundation
import ODK
import ODYCore
import Observation

/// A window's Chromium Browser in one profile, as ADK's `ChromiumBrowser`.
@MainActor
@Observable
final class ChromiumBrowser: Browser {
    private(set) var extensionActions: [ExtensionAction] = []
    private(set) var extensionPopup: ExtensionPopup?
    let events: AsyncStream<BrowserEvent>
    @ObservationIgnored private let continuation: AsyncStream<BrowserEvent>.Continuation
    @ObservationIgnored private let delegate = BrowserDelegate()
    @ObservationIgnored private var core: ODYBrowser?

    init(profile: ODYProfile?, windowID: UUID, type: BrowserType, claiming created: CreatedBrowser.ID?) {
        (events, continuation) = AsyncStream<BrowserEvent>.makeStream()
        delegate.browser = self
        core = profile?.browser(
            inWindow: windowID.uuidString, popup: type == .popup, createdBrowserIdentifier: created ?? -1,
            delegate: delegate)
    }

    func runExtensionAction(_ id: ExtensionAction.ID) { core?.executeExtensionAction(id) }
    func setExtensionPinned(_ pinned: Bool, id: ExtensionAction.ID) { core?.setExtension(id, pinned: pinned) }
    func showExtensionMenu(for id: ExtensionAction.ID) { core?.showExtensionContextMenu(id) }
    func closeExtensionPopup() { core?.closeExtensionPopup() }

    fileprivate func updated(_ actions: [ExtensionAction]) {
        if actions != extensionActions { extensionActions = actions }
    }

    fileprivate func popupOpened(_ extensionID: String, view: NSView, size: CGSize) {
        extensionPopup = ExtensionPopup(extensionID: extensionID, view: view, size: size) { [weak self] in
            self?.core?.focusExtensionPopup()
        }
    }

    fileprivate func popupResized(_ size: CGSize) { extensionPopup?.size = size }
    fileprivate func popupClosed() { extensionPopup = nil }

    fileprivate func opened(_ page: ODYPage, active: Bool) {
        continuation.yield(.opened(ChromiumPage(id: UUID(), page: page, delegate: PageDelegate()), isActive: active))
    }

    fileprivate func restored(_ pages: [ODYPage], lastSessionIDs: [NSNumber]) {
        var restored: [RestoredPage] = []
        for (id, page) in zip(lastSessionIDs, pages) {
            restored.append(
                RestoredPage(
                    lastSessionID: id.int32Value, page: ChromiumPage(id: UUID(), page: page, delegate: PageDelegate())))
        }
        continuation.yield(.restoredPages(restored))
    }
}

@MainActor
private final class BrowserDelegate: NSObject, ODYBrowserDelegate {
    weak var browser: ChromiumBrowser?

    func browser(_ browser: ODYBrowser, didUpdate actions: [ODYExtensionToolbarAction]) {
        self.browser?.updated(
            actions.map { action in
                ExtensionAction(
                    id: action.identifier, name: action.accessibleName, tooltip: action.tooltip, icon: action.icon,
                    isEnabled: action.isEnabled, pinnedPosition: action.pinnedPosition < 0 ? nil : action.pinnedPosition
                )
            })
    }

    func browser(_ browser: ODYBrowser, didOpenExtensionPopup extensionIdentifier: String, view: NSView, size: NSSize) {
        self.browser?.popupOpened(extensionIdentifier, view: view, size: size)
    }

    func browser(_ browser: ODYBrowser, didResizeExtensionPopup size: NSSize) { self.browser?.popupResized(size) }
    func browserDidCloseExtensionPopup(_ browser: ODYBrowser) { self.browser?.popupClosed() }
    func browser(_ browser: ODYBrowser, didOpen page: ODYPage, active: Bool) {
        self.browser?.opened(page, active: active)
    }

    func browser(_ browser: ODYBrowser, didRestore pages: [ODYPage], lastSessionIDs: [NSNumber]) {
        self.browser?.restored(pages, lastSessionIDs: lastSessionIDs)
    }
}
