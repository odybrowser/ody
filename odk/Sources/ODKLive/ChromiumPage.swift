import AppKit
import Foundation
import ODK
import ODYCore
import Observation

@MainActor
@Observable
final class ChromiumPage: Page, MediaSession {
    let id: UUID
    private(set) var url: URL?
    private(set) var committedURL: URL?
    fileprivate(set) var statusText: String?
    private(set) var title = ""
    private(set) var isLoading = false
    private(set) var loadProgress = 0.0
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var favicon: NSImage?
    private(set) var securityLevel = SecurityLevel.neutral
    private(set) var fullscreenOrigin: String?
    private(set) var rootBackgroundColor: NSColor?
    private(set) var isReadyToDisplay = false
    private(set) var navigationResult: NavigationResult?
    private(set) var lifecycle = PageLifecycle.active
    private(set) var holdsFreezeVote = false
    private(set) var blockedPopups: [BlockedPopup] = []
    private(set) var confirmations: [PageConfirmation] = []
    private(set) var isCameraOn = false
    private(set) var isMicrophoneOn = false
    private(set) var isRecording = false
    private(set) var isAudible = false
    private(set) var tabTraits: Set<TabTrait> = []
    fileprivate(set) var canShareThisTab = false
    private var muted = false
    private(set) var hasFocus = false
    var isTextFieldActive: Bool { page?.isTextFieldActive ?? false }
    private(set) var state: MediaSessionState?
    private(set) var zoomFactor: Float = 1
    private(set) var isPageScaled = false
    private(set) var crash: PageCrash?
    @ObservationIgnored var navigationPolicy: ((URL, OpenDisposition?, Bool) -> NavigationPolicy)?
    @ObservationIgnored var canNavigateExternally: ((NavigationDirection) -> Bool)?
    let events: AsyncStream<PageEvent>

    @ObservationIgnored private var page: ODYPage?
    @ObservationIgnored private let delegate: PageDelegate
    @ObservationIgnored private let continuation: AsyncStream<PageEvent>.Continuation
    @ObservationIgnored private let hostingView = PageHostingView()
    @ObservationIgnored private var dialogs: [ObjectIdentifier: PageDialog] = [:]
    @ObservationIgnored private var permissionRequests: [ObjectIdentifier: PagePermissionRequest] = [:]
    @ObservationIgnored private var extensionRequests: [ObjectIdentifier: PageExtensionRequest] = [:]
    @ObservationIgnored private var hasPictureInPictureController = false
    @ObservationIgnored private var webDialogs: [ObjectIdentifier: WebDialog] = [:]
    @ObservationIgnored private var isObservingThumbnails = false
    @ObservationIgnored private var isCasting = false

    var view: NSView { hostingView }
    var tabSessionID: Int32 { page?.tabSessionID ?? -1 }
    let profileID: UUID
    var mediaSession: any MediaSession { self }
    var selectedText: String { page?.selectedText ?? "" }
    let devTools: any PageDevTools

    var isMuted: Bool {
        get { muted }
        set {
            page?.isMuted = newValue
            muted = newValue
        }
    }

    func requestPictureInPicture() -> Bool { page?.requestPictureInPicture() ?? false }
    func requestPictureInPictureForMutedVideo() -> Bool { page?.requestPictureInPictureForMutedVideo() ?? false }
    func exitPictureInPicture(pausing: Bool) -> Bool { page?.exitPictureInPicture(pausing: pausing) ?? false }
    func play() { page?.playMediaSession() }
    func pause() { page?.pauseMediaSession() }
    func playNextTrack() { page?.playNextMediaSessionTrack() }
    func playPreviousTrack() { page?.playPreviousMediaSessionTrack() }
    func setVolume(_ volume: Double) { page?.mediaSessionVolume = volume }
    func seek(toSeconds seconds: Int) { page?.seekMediaSession(toSeconds: Int64(seconds)) }
    func toggleMicrophone() { page?.toggleMediaSessionMicrophone() }
    func toggleCamera() { page?.toggleMediaSessionCamera() }

    var position: MediaPosition? {
        page?.mediaSessionPosition.map {
            MediaPosition(
                currentTime: $0.currentTime, duration: $0.duration, playbackRate: $0.playbackRate,
                endOfMedia: $0.endOfMedia)
        }
    }

    init(id: UUID, page: ODYPage, delegate: PageDelegate) {
        self.id = id
        self.page = page
        self.delegate = delegate
        profileID = UUID(uuidString: page.profileID) ?? BrowserProfile.initialID
        devTools = ChromiumPageDevTools(core: page.devTools)
        (events, continuation) = AsyncStream<PageEvent>.makeStream()
        delegate.content = self
        page.delegate = delegate
        // A share that took the page before it had a delegate; from here the engine tells, as Arc's.
        canShareThisTab = page.canShareThisTab
        stateChanged()
    }

    func load(_ url: URL) { page?.load(url) }
    func goBack() { page?.goBack() }
    func goForward() { page?.goForward() }
    func reload() { page?.reload() }
    func reloadBypassingCache() { page?.reloadBypassingCache() }
    func clearCookiesAndRefreshPage() { page?.clearSiteDataAndReload() }
    func showCertificateDialog() { page?.showCertificateDialog() }
    func setZoomFactor(_ factor: Float) { page?.zoomFactor = factor }
    func resetZoomAndScaleFactors() { page?.resetZoomAndScaleFactors() }
    func savePage() { page?.save() }
    func print() { page?.printPage() }
    var canCast: Bool { page?.canCast ?? false }
    func cast() {
        // Chromium asks for the page to be shown before it builds the dialog; answered after it, that takes key
        // back and closes the dialog.
        isCasting = true
        defer { isCasting = false }
        _ = page?.cast()
    }
    func exitFullscreen() { page?.exitFullscreen() }
    func stopLoading() { page?.stopLoading() }
    func activate() { page?.activate() }
    func discard() -> LifecycleOutcome { ask { $0.discard(withBlocks: $1) } }
    func voteToFreeze() -> LifecycleOutcome {
        defer { holdsFreezeVote = page?.holdsFreezeVote == true }
        return ask { $0.voteToFreeze(withBlocks: $1) }
    }
    func releaseFreezeVote() {
        page?.releaseFreezeVote()
        holdsFreezeVote = false
    }
    func requestsInFlight() async -> Int? {
        guard let page else { return nil }
        return await withCheckedContinuation { continuation in
            page.countRequests { count in continuation.resume(returning: count < 0 ? nil : count) }
        }
    }
    func openBlockedPopup(_ id: Int32) { page?.openBlockedPopup(id) }
    private func ask(
        _ request: (ODYPage, AutoreleasingUnsafeMutablePointer<NSIndexSet?>) -> ODYPageLifecycleOutcome
    ) -> LifecycleOutcome {
        guard let page else { return .unknown }
        var blocks: NSIndexSet?
        return LifecycleOutcome(core: request(page, &blocks), blocks: blocks)
    }
    func shareThisTab() { page?.shareThisTab() }
    func stopSharingThisTab() { page?.stopSharingThisTab() }
    func find(_ text: String, direction: FindDirection, findMatch: Bool) {
        page?.findText(text, forward: direction != .backward, findMatch: findMatch)
    }
    func stopFinding() { page?.stopFinding() }
    @discardableResult
    func move(toWindow windowID: UUID) -> Bool { page?.moveToWindow(withIdentifier: windowID.uuidString) ?? false }

    func duplicate() -> (any Page)? {
        page?.clone().map { ChromiumPage(id: UUID(), page: $0, delegate: PageDelegate()) }
    }

    var frameIDs: [PageFrameID] { page?.frameIDs.map(PageFrameID.init(token:)) ?? [] }

    func insertStyleSheet(_ css: String, in frame: PageFrameID) async -> StyleSheetResult {
        guard let page else { return .frameGone }
        return await withCheckedContinuation { reply in
            page.insertStyleSheet(css, inFrame: frame.token) { result in
                reply.resume(returning: StyleSheetResult(rawValue: result.rawValue) ?? .disconnected)
            }
        }
    }

    func captureFullPage(_ completion: @escaping @MainActor (NSImage?) -> Void) {
        guard let page else { return completion(nil) }
        page.captureFullPage { image in MainActor.assumeIsolated { completion(image) } }
    }

    /// Core answers on the main thread.
    func snapshot(_ completion: @escaping @MainActor (NSImage?) -> Void) {
        guard let page else { return completion(nil) }
        page.snapshot { image in MainActor.assumeIsolated { completion(image) } }
    }

    func hoveredElementRect(at point: CGPoint) async -> CGRect? {
        guard let page else { return nil }
        return await withCheckedContinuation { continuation in
            page.hoveredElementRect(at: point) { continuation.resume(returning: $0?.rectValue) }
        }
    }

    func startObservingThumbnails() {
        guard !isObservingThumbnails, let page else { return }
        isObservingThumbnails = true
        page.startObservingThumbnails()
    }

    func stopObservingThumbnails() {
        guard isObservingThumbnails else { return }
        isObservingThumbnails = false
        page?.stopObservingThumbnails()
    }

    func requestThumbnail() {
        startObservingThumbnails()
        page?.requestThumbnail()
    }

    func close() { page?.close() }

    func drop() {
        page?.drop()
        finish()
    }

    fileprivate func stateChanged() {
        guard let page else { return }
        if let url = page.url, url != self.url { self.url = url }
        if let url = page.committedURL, url != committedURL { committedURL = url }
        let title = page.title.isEmpty ? (url?.host() ?? "") : page.title
        if title != self.title { self.title = title }
        if page.isLoading != isLoading { isLoading = page.isLoading }
        let progress = page.isLoading ? page.loadProgress : 1
        if progress != loadProgress { loadProgress = progress }
        if page.canGoBack != canGoBack { canGoBack = page.canGoBack }
        if page.canGoForward != canGoForward { canGoForward = page.canGoForward }
        let favicon = page.favicon
        if favicon !== self.favicon { self.favicon = favicon }
        let level = SecurityLevel(core: page.securityLevel)
        if level != securityLevel { securityLevel = level }
        let origin = page.fullscreenOrigin
        if fullscreenOrigin != origin { fullscreenOrigin = origin }
        let background = page.rootBackgroundColor
        if background != rootBackgroundColor { rootBackgroundColor = background }
        if page.isReadyToDisplay != isReadyToDisplay { isReadyToDisplay = page.isReadyToDisplay }
        let result = NavigationResult(core: page.navigationResult)
        if result != navigationResult { navigationResult = result }
        let lifecycle = PageLifecycle(core: page.lifecycle)
        if lifecycle != self.lifecycle { self.lifecycle = lifecycle }
        if page.holdsFreezeVote != holdsFreezeVote { holdsFreezeVote = page.holdsFreezeVote }
        let popups = [BlockedPopup](core: page.blockedPopups)
        if popups != blockedPopups { blockedPopups = popups }
        if page.isCameraOn != isCameraOn { isCameraOn = page.isCameraOn }
        if page.isMicrophoneOn != isMicrophoneOn { isMicrophoneOn = page.isMicrophoneOn }
        if page.isRecording != isRecording { isRecording = page.isRecording }
        if page.isAudible != isAudible { isAudible = page.isAudible }
        let traits = Set(page.tabTraits.compactMap(TabTrait.init(rawValue:)))
        if traits != tabTraits { tabTraits = traits }
        if page.isMuted != muted { muted = page.isMuted }
        if page.hasFocus != hasFocus { hasFocus = page.hasFocus }
        let state = MediaSessionState.Status(core: page.mediaSessionStatus).map {
            MediaSessionState(
                status: $0, contentType: .init(core: page.mediaContentType),
                hasNextTrack: page.mediaSessionHasNextTrack, hasPreviousTrack: page.mediaSessionHasPreviousTrack,
                isMuted: page.isMediaSessionMuted, volume: page.mediaSessionVolume,
                canToggleMicrophone: page.mediaSessionCanToggleMicrophone,
                canToggleCamera: page.mediaSessionCanToggleCamera, isMicrophoneOn: page.isMediaSessionMicrophoneOn,
                isCameraOn: page.isMediaSessionCameraOn)
        }
        if state != self.state { self.state = state }
        if page.zoomFactor != zoomFactor { zoomFactor = page.zoomFactor }
        if page.isPageScaled != isPageScaled { isPageScaled = page.isPageScaled }
        updateHostedView()
    }

    fileprivate func opened(_ page: ODYPage, url: URL?, disposition: ODYPageOpenDisposition, byPage: Bool) {
        let opened = ChromiumPage(id: UUID(), page: page, delegate: PageDelegate())
        continuation.yield(
            .opened(
                opened, url: url, disposition: .withModifiers(OpenDisposition(core: disposition)), byPage: byPage))
    }

    fileprivate func wantsActivation() {
        if page != nil, !isCasting { continuation.yield(.wantsActivation) }
    }

    fileprivate func openLinkInIncognitoWindow(_ url: URL) {
        if page != nil { continuation.yield(.openLinkInIncognitoWindow(url)) }
    }

    fileprivate func openLinkInLittleWindow(_ url: URL) {
        if page != nil { continuation.yield(.openLinkInLittleWindow(url)) }
    }

    fileprivate func rendererGone(_ exit: ODYPageRendererExit) {
        statusText = nil
        if let crash = PageCrash(rendererExit: exit), crash != self.crash { self.crash = crash }
    }

    fileprivate func rendererReady() {
        if crash != nil { crash = nil }
    }

    fileprivate func dialogRequested(_ core: ODYPageDialog) {
        let dialog = PageDialog(
            kind: .init(core: core), title: core.title, message: core.message,
            offersSuppression: core.offersSuppression
        ) { [weak self] accepted, text, suppress in
            self?.dialogs.removeValue(forKey: ObjectIdentifier(core))
            accepted ? core.accept(withText: text, suppress: suppress) : core.cancel(withSuppress: suppress)
        }
        dialogs[ObjectIdentifier(core)] = dialog
        continuation.yield(.dialog(dialog))
    }

    fileprivate func dialogDismissed(_ core: ODYPageDialog) {
        if let dialog = dialogs.removeValue(forKey: ObjectIdentifier(core)) {
            continuation.yield(.dialogDismissed(dialog))
        }
    }

    fileprivate func permissionRequested(_ core: ODYPagePermissionRequest) {
        let request = PagePermissionRequest(
            nameOrOrigin: core.nameOrOrigin, nameIsOrigin: core.nameIsOrigin,
            kinds: core.kinds.compactMap { PermissionKind(core: $0.intValue) }
        ) { core.respond($0.core) }
        permissionRequests[ObjectIdentifier(core)] = request
        continuation.yield(.permissionRequest(request))
    }

    fileprivate func permissionRequestClosed(_ core: ODYPagePermissionRequest) {
        if let request = permissionRequests.removeValue(forKey: ObjectIdentifier(core)) {
            continuation.yield(.permissionRequestClosed(request))
        }
    }

    /// The engine declines a request released unanswered, so this page's go with it.
    fileprivate func extensionRequested(_ core: ODYPageExtensionRequest) {
        let request = PageExtensionRequest(
            kind: core.kind == .uninstall ? .uninstall : .install, extensionID: core.extensionIdentifier,
            name: core.name,
            icon: core.icon, permissions: core.permissions
        ) { [weak self] accepted in
            self?.extensionRequests.removeValue(forKey: ObjectIdentifier(core))
            core.respond(accepted)
        }
        extensionRequests[ObjectIdentifier(core)] = request
        continuation.yield(.extensionRequest(request))
    }

    fileprivate func extensionRequestClosed(_ core: ODYPageExtensionRequest) {
        if let request = extensionRequests.removeValue(forKey: ObjectIdentifier(core)) {
            continuation.yield(.extensionRequestClosed(request))
        }
    }

    fileprivate func credentialsSubmitted(_ core: ODYPagePasswordSaveRequest) {
        let request = PagePasswordSaveRequest(isUpdate: core.isUpdate) { response in
            switch response {
            case .save: core.save()
            case .cancel: core.cancel()
            case .neverAskAgain: core.neverAskAgain()
            }
        }
        continuation.yield(.passwordSaveRequest(request))
    }

    fileprivate func autofillSaveRequest(_ core: ODYPageAutofillSaveRequest) -> PageAutofillSaveRequest {
        PageAutofillSaveRequest { save in save ? core.save() : core.cancel() }
    }

    fileprivate func creditCardInfoSubmitted(_ core: ODYPageAutofillSaveRequest) {
        continuation.yield(.creditCardInfoSaveRequest(autofillSaveRequest(core)))
    }

    fileprivate func addressEntrySubmitted(_ core: ODYPageAutofillSaveRequest) {
        continuation.yield(.addressEntrySaveRequest(autofillSaveRequest(core)))
    }

    fileprivate func pictureInPicture(
        _ event: ODYPagePictureInPictureEvent, view: NSView?, rect: NSRect, value: Int
    ) {
        guard page != nil, let event = PictureInPictureEvent(core: event, view: view, rect: rect, value: value)
        else { return }
        if case .created = event { hasPictureInPictureController = true }
        if case .destroyed = event { hasPictureInPictureController = false }
        continuation.yield(.pictureInPicture(event))
    }

    fileprivate func webDialogShown(_ core: ODYPageWebDialog) {
        guard page != nil else { return }
        let dialog = WebDialog(
            title: core.title, accessibleTitle: core.accessibleTitle, preferredSize: core.preferredSize,
            minimumSize: core.minimumSize, view: core.view)
        webDialogs[ObjectIdentifier(core)] = dialog
        continuation.yield(.webDialog(dialog))
    }

    fileprivate func webDialogClosed(_ core: ODYPageWebDialog) {
        if let dialog = webDialogs.removeValue(forKey: ObjectIdentifier(core)) {
            continuation.yield(.webDialogClosed(dialog))
        }
    }

    fileprivate func thumbnailReady(_ thumbnail: NSImage) {
        if page != nil { continuation.yield(.thumbnail(thumbnail)) }
    }

    fileprivate func confirmationRequested(_ confirmation: PageConfirmation) {
        guard page != nil, !confirmations.contains(where: { $0.id == confirmation.id }) else { return }
        confirmations.append(confirmation)
    }

    fileprivate func confirmationClosed(_ id: UInt64) {
        guard let index = confirmations.firstIndex(where: { $0.id == id }) else { return }
        confirmations.remove(at: index).closed()
    }

    fileprivate func interacted() {
        if page != nil { continuation.yield(.interacted) }
    }

    fileprivate func consumedKey(_ keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, type: KeyEventType) {
        if page != nil { continuation.yield(.consumedKey(keyCode: keyCode, modifierFlags: modifierFlags, type: type)) }
    }

    fileprivate func found(_ result: FindResult) {
        if page != nil { continuation.yield(.findResult(result)) }
    }

    fileprivate func navigateExternally(_ direction: NavigationDirection) {
        if page != nil { continuation.yield(.navigateExternally(direction)) }
    }

    fileprivate func closeCancelled() {
        if page != nil { continuation.yield(.closeCancelled) }
    }

    fileprivate func moved(toWindow windowID: UUID) {
        if page != nil { continuation.yield(.movedToWindow(windowID)) }
    }

    fileprivate func closed(_ sessionID: PageSessionID?) {
        guard page != nil else { return }
        continuation.yield(.closed(sessionID))
        finish()
    }

    private func updateHostedView() {
        hostingView.show(page?.view)
    }

    /// The engine destroys a closing page's picture-in-picture after the page reports closed, so that event is sent
    /// for it here.
    private func finish() {
        page = nil
        state = nil
        dialogs = [:]
        permissionRequests = [:]
        extensionRequests = [:]
        for confirmation in confirmations { confirmation.closed() }
        confirmations = []
        // The engine closes a page's dialogs after the page reports closed.
        for dialog in webDialogs.values { continuation.yield(.webDialogClosed(dialog)) }
        webDialogs = [:]
        if hasPictureInPictureController {
            hasPictureInPictureController = false
            continuation.yield(.pictureInPicture(.destroyed))
        }
        continuation.finish()
        hostingView.show(nil)
    }
}

/// Holds the engine's view, which changes once the page's profile has loaded.
@MainActor
private final class PageHostingView: NSView {
    private var pageView: NSView?

    func show(_ view: NSView?) {
        guard pageView !== view else { return }
        if pageView?.superview === self { pageView?.removeFromSuperview() }
        pageView = view
        guard let view else { return }
        view.removeFromSuperview()
        view.translatesAutoresizingMaskIntoConstraints = true
        view.frame = bounds
        view.autoresizingMask = [.width, .height]
        addSubview(view)
    }
}

@MainActor
final class PageDelegate: NSObject, ODYPageDelegate {
    weak var content: ChromiumPage?

    func pageDidChangeState(_ page: ODYPage) { content?.stateChanged() }

    func page(_ page: ODYPage, didChangeStatusText text: String) {
        content?.statusText = text.isEmpty ? nil : text
    }

    func page(
        _ page: ODYPage, didOpen openedPage: ODYPage, targetURL: URL?, disposition: ODYPageOpenDisposition, byPage: Bool
    ) {
        content?.opened(openedPage, url: targetURL, disposition: disposition, byPage: byPage)
    }

    func pageWantsActivation(_ page: ODYPage) { content?.wantsActivation() }

    func page(_ page: ODYPage, openLinkInIncognitoWindow url: URL) { content?.openLinkInIncognitoWindow(url) }

    func page(_ page: ODYPage, openLinkInLittleWindow url: URL) { content?.openLinkInLittleWindow(url) }

    func page(_ page: ODYPage, rendererGone exit: ODYPageRendererExit) { content?.rendererGone(exit) }

    func pageRendererReady(_ page: ODYPage) { content?.rendererReady() }

    func page(_ page: ODYPage, onShareThisTabStateChanged shareable: Bool) {
        if content?.canShareThisTab != shareable { content?.canShareThisTab = shareable }
    }

    func page(_ page: ODYPage, didRequest dialog: ODYPageDialog) { content?.dialogRequested(dialog) }

    func page(_ page: ODYPage, didDismiss dialog: ODYPageDialog) { content?.dialogDismissed(dialog) }

    func page(_ page: ODYPage, didRequestPermission request: ODYPagePermissionRequest) {
        content?.permissionRequested(request)
    }

    func page(_ page: ODYPage, didClose request: ODYPagePermissionRequest) {
        content?.permissionRequestClosed(request)
    }

    func page(_ page: ODYPage, didRequestExtension request: ODYPageExtensionRequest) {
        content?.extensionRequested(request)
    }

    func page(_ page: ODYPage, didClose request: ODYPageExtensionRequest) {
        content?.extensionRequestClosed(request)
    }

    func page(_ page: ODYPage, didSubmitCredentials request: ODYPagePasswordSaveRequest) {
        content?.credentialsSubmitted(request)
    }

    func page(_ page: ODYPage, didSubmitCreditCardInfo request: ODYPageAutofillSaveRequest) {
        content?.creditCardInfoSubmitted(request)
    }

    func page(_ page: ODYPage, didSubmitAddressEntry request: ODYPageAutofillSaveRequest) {
        content?.addressEntrySubmitted(request)
    }

    func page(
        _ page: ODYPage, pictureInPicture event: ODYPagePictureInPictureEvent, view: NSView?, rect: NSRect, value: Int
    ) {
        content?.pictureInPicture(event, view: view, rect: rect, value: value)
    }

    func page(_ page: ODYPage, didShow dialog: ODYPageWebDialog) { content?.webDialogShown(dialog) }

    func page(_ page: ODYPage, didClose dialog: ODYPageWebDialog) { content?.webDialogClosed(dialog) }

    func page(_ page: ODYPage, thumbnailReady thumbnail: NSImage) { content?.thumbnailReady(thumbnail) }

    func page(
        _ page: ODYPage, didConsumeKey keyCode: UInt16, with modifierFlags: NSEvent.ModifierFlags,
        underlyingEventType type: ODYKeyEventType
    ) {
        if let type = KeyEventType(rawValue: type.rawValue) {
            content?.consumedKey(keyCode, modifierFlags: modifierFlags, type: type)
        }
    }

    func page(
        _ page: ODYPage, didRequestConfirmation identifier: UInt64, kind: ODYPageConfirmationKind, message: String,
        acceptLabel: String?, cancelLabel: String?, reply: @escaping (ODYPageConfirmationAnswer) -> Void
    ) {
        guard let kind = PageConfirmation.Kind(rawValue: kind.rawValue) else { return }
        content?.confirmationRequested(
            PageConfirmation(
                id: identifier, kind: kind, message: message, acceptLabel: acceptLabel, cancelLabel: cancelLabel
            ) { answer in
                if let answer = ODYPageConfirmationAnswer(rawValue: answer.rawValue) { reply(answer) }
            })
    }

    func page(_ page: ODYPage, didCloseConfirmation identifier: UInt64) {
        content?.confirmationClosed(identifier)
    }

    func pageDidReceiveInteraction(_ page: ODYPage) { content?.interacted() }

    func page(_ page: ODYPage, didFindMatches numberOfMatches: Int32, activeMatchOrdinal: Int32) {
        content?.found(FindResult(numberOfMatches: Int(numberOfMatches), activeMatchOrdinal: Int(activeMatchOrdinal)))
    }

    func page(_ page: ODYPage, canExternallyNavigate direction: ODYPageNavigationDirection) -> Bool {
        content?.canNavigateExternally?(direction == .forward ? .forward : .back) ?? false
    }

    func page(
        _ page: ODYPage, decidePolicyForNavigationTo url: URL, disposition: NSNumber?, consumedUserActivation: Bool
    ) -> ODYPageNavigationPolicy {
        switch content?.navigationPolicy?(
            url, .forRequest(disposition.map { OpenDisposition(core: ODYPageOpenDisposition(rawValue: $0.intValue)) }),
            consumedUserActivation)
        {
        case .newPage: .newPage
        case .littleWindow: .littleWindow
        case .splitView: .splitView
        case .ignore: .ignore
        case .navigate, nil: .navigate
        }
    }

    func page(_ page: ODYPage, willExternallyNavigate direction: ODYPageNavigationDirection) {
        content?.navigateExternally(direction == .forward ? .forward : .back)
    }

    func pageDidCancelClose(_ page: ODYPage) { content?.closeCancelled() }

    func page(_ page: ODYPage, didMoveToWindowWithIdentifier windowID: String) {
        if let windowID = UUID(uuidString: windowID) { content?.moved(toWindow: windowID) }
    }

    func page(_ page: ODYPage, didCloseWithSessionID sessionID: Int32) {
        content?.closed(sessionID < 0 ? nil : PageSessionID(rawValue: sessionID))
    }
}

extension SecurityLevel {
    init(core: ODYPageSecurityLevel) {
        switch core {
        case .secure: self = .secure
        case .warning: self = .warning
        case .dangerous: self = .dangerous
        default: self = .neutral
        }
    }
}

extension NavigationResult {
    init?(core: ODYPageNavigationResult) {
        switch core {
        case .loaded: self = .loaded
        case .failed: self = .failed
        default: return nil
        }
    }
}

extension MediaSessionState.Status {
    init?(core: ODYPageMediaSessionStatus) {
        switch core {
        case .active: self = .active
        case .ducking: self = .ducking
        case .suspended: self = .suspended
        case .inactive: self = .inactive
        default: return nil
        }
    }
}

extension MediaSessionState.ContentType {
    init?(core: ODYPageMediaContentType) {
        switch core {
        case .audioOnly: self = .audioOnly
        case .videoOnly: self = .videoOnly
        case .audioVideo: self = .audioVideo
        default: return nil
        }
    }
}

extension PictureInPictureEvent {
    @MainActor init?(core: ODYPagePictureInPictureEvent, view: NSView?, rect: NSRect, value: Int) {
        switch core {
        case .created:
            guard let view else { return nil }
            self = .created(PictureInPictureController(view: view, sourceBounds: rect))
        case .show: self = .show
        case .hide: self = .hide
        case .close: self = .close
        case .resolutionChanged: self = .resolutionChanged(rect.size)
        case .destroyed: self = .destroyed
        case .playbackStateChanged:
            self = .playbackStateChanged([.playing, .paused, .endOfVideo][min(max(value, 0), 2)])
        case .playPauseVisibilityChanged: self = .playPauseVisibilityChanged(value != 0)
        @unknown default: return nil
        }
    }
}

extension PageCrash {
    /// Nil for the exits Arc shows no crashed page for: normal, still running, launch failed. Evicted for memory reads
    /// as out of memory, Ody's own choice.
    init?(rendererExit: ODYPageRendererExit) {
        switch rendererExit {
        case .abnormal, .crashed: self = .crashed
        case .killed: self = .killed
        case .outOfMemory, .evictedForMemory: self = .outOfMemory
        default: return nil
        }
    }
}

extension PageDialog.Kind {
    @MainActor init(core: ODYPageDialog) {
        switch core.kind {
        case .confirm: self = .confirm
        case .prompt: self = .prompt(defaultText: core.defaultText)
        case .beforeUnload: self = .beforeUnload(isReload: core.isReload)
        case .alert: self = .alert
        @unknown default: self = .alert
        }
    }
}

extension PermissionKind {
    /// `ody::PermissionKind` in `core/public/page.h`.
    init?(core: Int) {
        let kinds: [PermissionKind] = [
            .ambientLogin, .ar, .cameraPanTiltZoom, .camera, .capturedSurfaceControl, .clipboard,
            .quota, .fileSystemAccess, .geolocation, .handTracking, .identityProvider,
            .idleDetection, .localFonts, .localNetwork, .loopbackNetwork, .microphone, .midiSysex, .multipleDownloads,
            .notifications, .keyboardLock, .pointerLock, .protocolHandler, .sensors, .storageAccess, .vr,
            .webAppInstallation, .windowManagement,
        ]
        guard kinds.indices.contains(core) else { return nil }
        self = kinds[core]
    }
}

extension PermissionResponse {
    var core: ODYPagePermissionResponse {
        switch self {
        case .allow: .allow
        case .allowThisTime: .allowThisTime
        case .deny: .deny
        case .dismiss: .dismiss
        }
    }
}

extension OpenDisposition {
    init(core: ODYPageOpenDisposition?) {
        switch core {
        case .backgroundTab: self = .backgroundTab
        case .newWindow: self = .newWindow
        case .popup: self = .popup
        case .splitView: self = .splitView
        default: self = .foregroundTab
        }
    }
}
