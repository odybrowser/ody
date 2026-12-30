import AppKit
import Observation

/// The engine's record of a closed page, valid until the app quits.
public struct PageSessionID: RawRepresentable, Hashable, Sendable {
    public let rawValue: Int32
    public init(rawValue: Int32) { self.rawValue = rawValue }
}

/// A page the engine brought back from the last session, live in the window whose browser reports it.
public struct RestoredPage {
    /// The session ID of its tab in the last session, as Arc's restoration data keeps it.
    public let lastSessionID: Int32
    public let page: any Page

    public init(lastSessionID: Int32, page: any Page) {
        self.lastSessionID = lastSessionID
        self.page = page
    }
}

/// Identifies one committed frame document for its lifetime.
public struct PageFrameID: Hashable, Sendable {
    package let token: String
    package init(token: String) { self.token = token }
}

public enum StyleSheetResult: Int, Sendable {
    case inserted, frameGone, rendererCrashed, disconnected, timedOut, unsupported
}

/// One page and its history. Observable, so views that read it update as it loads.
@MainActor
public protocol Page: AnyObject, Observable {
    /// A hovered link's address as the engine elides it to the page's width, nil when the pointer leaves it.
    var statusText: String? { get }
    /// The page's own identity, never its tab's, as Arc's content IDs are.
    var id: UUID { get }
    var url: URL? { get }
    /// The address of the last navigation the page committed, as ArcCore's page URL: one a load asks for or
    /// redirects through never shows here.
    var committedURL: URL? { get }
    var title: String { get }
    var isLoading: Bool { get }
    var loadProgress: Double { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    /// The engine's session ID of the page's tab, as Arc's restoration data stores it. A discard gives the tab a new one.
    var tabSessionID: Int32 { get }
    /// The profile whose context the page was made in, its own or its incognito one, as ADK's `BrowserContextID`.
    /// A move to another window keeps it.
    var profileID: UUID { get }
    /// The icon the engine's favicon driver chose for the page, nil until it has one.
    var favicon: NSImage? { get }
    var securityLevel: SecurityLevel { get }
    /// The requesting frame's origin while this page fills the display.
    var fullscreenOrigin: String? { get }
    func exitFullscreen()
    /// The page's root background colour from its compositor frames, as ADK's `rootBackgroundColor`: nil until the
    /// first frame, then kept across navigations and crashes.
    var rootBackgroundColor: NSColor? { get }
    /// As ADK's `isReadyToDisplay`: the page has a frame to show, from its renderer's first one on.
    var isReadyToDisplay: Bool { get }
    /// Nil from a navigation's start until its document loads or fails, as Arc's ADK reports it.
    var navigationResult: NavigationResult? { get }
    /// While the page captures from them, as ADK's media session state reports.
    var isCameraOn: Bool { get }
    var isMicrophoneOn: Bool { get }
    /// The page captures the camera and the microphone, as ADK's `isRecording`: one of them alone doesn't count.
    var isRecording: Bool { get }
    /// While the page plays sound, as ADK's `isAudible`, muted or not.
    var isAudible: Bool { get }
    /// The tab's active alerts in the engine, as ADK's `tabTraits`.
    var tabTraits: Set<TabTrait> { get }
    /// As Arc's `shareable`, from the engine's `onShareThisTabStateChanged`: a tab share could switch to this page,
    /// or shares it.
    var canShareThisTab: Bool { get }
    /// As ADK's `setWebContentsMuted`; kept across navigations.
    var isMuted: Bool { get set }
    /// While the page has the keyboard, as ADK's `hasFocus`: false again once its window isn't key.
    var hasFocus: Bool { get }
    /// The page's focused element takes text, as ArcCore's `freeformTextFieldActive` or `passwordTextFieldActive`.
    var isTextFieldActive: Bool { get }
    /// What the user last selected in the page, as ArcCore's cached `selectedText`: a script's selection doesn't count
    /// and a navigation keeps it. Empty when nothing was selected.
    var selectedText: String { get }
    /// As ADK's `zoomLevel`, a factor: the engine's zoom for the page's host in its profile, so every page of the
    /// host follows a change.
    var zoomFactor: Float { get }
    /// While a pinch has scaled the page.
    var isPageScaled: Bool { get }
    /// The page's media, as ADK's media session.
    var mediaSession: any MediaSession { get }
    /// The page's DevTools, as ArcCore's `ArcWebContentsDevTools`.
    var devTools: any PageDevTools { get }
    /// Why the renderer is gone, nil once a new one is ready, as after a reload.
    var crash: PageCrash? { get }
    /// Asked before a link the page made navigates it, with no disposition or `splitView` while ⌥ is held
    /// (`OpenDisposition.forRequest`), and before it makes any page the page opens, as ADK's
    /// `decidePolicyForNavigationAction`. A new page comes as an `opened` event, a Little window's in a created
    /// browser. The engine waits for the answer.
    var navigationPolicy: ((URL, OpenDisposition?, _ consumedUserActivation: Bool) -> NavigationPolicy)? { get set }
    /// Asked when a history swipe finds nowhere to go that way in the page's own history: whether the app can go
    /// there itself, as ADK's `webContents:canExternallyNavigate:`. The engine waits for the answer.
    var canNavigateExternally: ((NavigationDirection) -> Bool)? { get set }
    /// Attach it only while the page is shown: a view outside a window is hidden to the engine.
    var view: NSView { get }
    var events: AsyncStream<PageEvent> { get }

    func load(_ url: URL)
    func goBack()
    func goForward()
    func reload()
    /// As Chrome's ⇧⌘R: the page and its resources from the network, not the cache.
    func reloadBypassingCache()
    /// As ADK's `clearCookiesAndRefreshPage`: all of the site's data, not only its cookies, then a reload from the
    /// network once it is gone.
    func clearCookiesAndRefreshPage()
    /// As ADK's `showCertificateDialog`: the page's certificate in the system's panel, as a sheet on its window.
    /// Nothing for a page without one.
    func showCertificateDialog()
    /// As ADK's `setZoomFactor`: kept for the page's host in its profile.
    func setZoomFactor(_ factor: Float)
    /// As ADK's `resetZoomAndScaleFactors`: 100 %, not the profile's default zoom, and the pinch undone.
    func resetZoomAndScaleFactors()
    /// As ADK's `save()`: Chrome's Save Page As panel over the page's window.
    func savePage()
    /// As ADK's `print()`: the engine's print preview for the page, which comes as a `webDialog` event. Nothing for a
    /// crashed page.
    func print()
    /// As ADK's `isCastEnabled`: the engine can cast and the page shows no dialog of its own.
    var canCast: Bool { get }
    /// As ADK's `cast`: Chrome's Cast dialog for the page, in a window of its own.
    func cast()
    func stopLoading()
    func activate()
    var lifecycle: PageLifecycle { get }
    func discard() -> LifecycleOutcome
    func voteToFreeze() -> LifecycleOutcome
    func releaseFreezeVote()
    var holdsFreezeVote: Bool { get }
    func requestsInFlight() async -> Int?
    var blockedPopups: [BlockedPopup] { get }
    func openBlockedPopup(_ id: Int32)
    var confirmations: [PageConfirmation] { get }
    /// As ADK's `shareThisTab` and `stopSharingThisTab`: the share switches to this page, or stops. Nothing unless
    /// `canShareThisTab`.
    func shareThisTab()
    func stopSharingThisTab()
    /// As ADK's `performFindInPage`: never case-sensitive, scrolling to the active match, its results as `findResult`
    /// events. Empty text clears the find.
    func find(_ text: String, direction: FindDirection, findMatch: Bool)
    /// As ADK's `stopFindInPage`: the active match stays selected.
    func stopFinding()
    /// A new page with this one's history, as ADK's `cloneWebContent`: in the same window, hidden, loading its entry at
    /// once. Nil once the page is gone.
    func duplicate() -> (any Page)?
    /// Moves the live page into another of the app's windows. History and the engine's tab identity stay. False when
    /// the engine left the page in the window it was in.
    @discardableResult
    func move(toWindow windowID: UUID) -> Bool
    /// Live, committed frame documents in breadth-first order, starting at the main frame.
    var frameIDs: [PageFrameID] { get }
    /// Inserts author CSS into this document. A timeout leaves insertion unconfirmed.
    func insertStyleSheet(_ css: String, in frame: PageFrameID) async -> StyleSheetResult
    /// Asks now for the page's last frame, for a window it leaves, as Arc's ADK does with a completion so a move need
    /// not wait for it. Nil while it has nothing drawn.
    func snapshot(_ completion: @escaping @MainActor (NSImage?) -> Void)
    /// As ADK's `captureFullPage`: the whole document at the display's scale, shown or not. Nil if it can't be drawn.
    func captureFullPage(_ completion: @escaping @MainActor (NSImage?) -> Void)
    /// As ADK's hovered element: the frame of the element under a point of the page's view, both in points from the
    /// view's top left. Nil over nothing and while a text field has focus.
    func hoveredElementRect(at point: CGPoint) async -> CGRect?
    /// As ADK's thumbnail observing, which Arc starts when a page's view loads. While observed, the engine makes a
    /// small picture of the page by itself and each comes as a `thumbnail` event: after a load and after a URL
    /// change inside the document, shown or not, and as the page stops being shown.
    func startObservingThumbnails()
    func stopObservingThumbnails()
    /// Asks the engine for a picture of the page now, as ADK's `requestThumbnail()`, which starts the observing it
    /// needs. A shown page's comes as a `thumbnail` event, or not at all while a navigation loads; a hidden page's
    /// last one comes again.
    func requestThumbnail()
    /// Closes as the user would: unload handlers run, and `closed` or `closeCancelled` follows.
    func close()
    /// Ends the page without unload handlers, unless its window agreed to leave. Events end.
    func drop()
}

/// As ADK's `KeyEventType`. A key press is a raw key down and, when it types something, a char.
public enum KeyEventType: Int, Sendable {
    case rawKeyDown, keyDown, keyUp, char
}

/// As ADK's `ArcNavigationDirection`.
public enum NavigationDirection: Sendable {
    case back, forward
}

public enum NavigationPolicy: Sendable {
    case navigate, newPage
    /// As ADK's `littleWindow` answer: the engine opens the page as a popup in a browser of its own, which comes as a
    /// created browser.
    case littleWindow
    /// As ADK's `splitView` answer: a new page, which comes as an `opened` event to go beside this one, and this one
    /// stays.
    case splitView
    /// As ADK's `ignoreAction`: the page neither navigates nor opens one; the app opens the address itself.
    case ignore
}

public enum PageEvent {
    /// The page opened another page, live in this page's window with its opener kept. The app installs it under a
    /// tab, or drops it. `byPage` tells the page's own open, as a link, a Shift-click or `window.open`, from one the
    /// engine made for the user, as its page menu's Open Link in New Window.
    case opened(any Page, url: URL?, disposition: OpenDisposition, byPage: Bool)
    /// The page asked to be shown, as `window.focus()` and a `window.open` reusing a named page do. The app selects
    /// its tab or ignores it.
    case wantsActivation
    /// The page menu's Open Link in Incognito Window, as ADK's `onOpenLinkInIncognitoWindow`: only the address. The
    /// engine offers it only on a page of a profile's own context.
    case openLinkInIncognitoWindow(URL)
    /// The page menu's Open Link in Little Ody, as ADK's `littleWindow` disposition, which the app answers by opening
    /// its own window: only the address.
    case openLinkInLittleWindow(URL)
    /// The page asked for a dialog; the app shows it and answers it once.
    case dialog(PageDialog)
    /// The engine closed the dialog: a navigation, a tab switch, a close. No answer is expected.
    case dialogDismissed(PageDialog)
    /// The page asked for permissions, while its tab is the selected one; the app answers it once.
    case permissionRequest(PagePermissionRequest)
    /// The engine took the request down: after the answer, or on a navigation, a close or a tab switch, which asks
    /// again when the tab is back, as Arc's ADK does.
    case permissionRequestClosed(PagePermissionRequest)
    /// The engine asks before it installs or removes an extension, as ADK queues the consent on the page; the app
    /// answers it once.
    case extensionRequest(PageExtensionRequest)
    /// The engine took the request down unanswered, as when the extension went away meanwhile.
    case extensionRequestClosed(PageExtensionRequest)
    /// The engine asks whether to keep the password of a sign-in, as ADK's `didSubmitCredentials`; the app answers
    /// it once. The engine takes a request down without telling, and an answer after that does nothing.
    case passwordSaveRequest(PagePasswordSaveRequest)
    /// The engine asks whether to keep the card a form was sent with, as ADK's `didSubmitCreditCardInfo`; the app
    /// answers it once.
    case creditCardInfoSaveRequest(PageAutofillSaveRequest)
    /// The same for an address, as ADK's `didSubmitAddressEntry`.
    case addressEntrySaveRequest(PageAutofillSaveRequest)
    /// What the engine asks of the app's window for the page's picture-in-picture video.
    case pictureInPicture(PictureInPictureEvent)
    /// The engine shows a dialog of its own over the page, as ADK's `onShowWebUIDialog`: print preview, for one,
    /// after `print()` or the page's `window.print()`. The app shows it over the page's window.
    case webDialog(WebDialog)
    /// The dialog closed itself, from its own buttons or Escape, or with its page, as ADK's `onDidCloseWebUIDialog`.
    case webDialogClosed(WebDialog)
    /// The page consumed an event of a key, as ADK's `webContents:didConsumeKey:withModifierFlags:underlyingEventType:`:
    /// the key's code, the modifier flags of its event and which of the key's events it was.
    case consumedKey(keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, type: KeyEventType)
    case interacted
    /// A thumbnail the engine made of the page, at one pixel a point, as ADK's thumbnail listeners get every one:
    /// the answer to `requestThumbnail()`, or one the engine made by itself while observed.
    case thumbnail(NSImage)
    /// A result of the page's find, as ADK's `onFindInPageResult`: each one the engine has.
    case findResult(FindResult)
    /// A swipe the app said it could take has ended, as ADK's `webContents:willExternallyNavigate:`.
    case navigateExternally(NavigationDirection)
    /// A `beforeunload` handler kept the page after `close()`.
    case closeCancelled
    case movedToWindow(UUID)
    /// The page is gone, after `close()` or without the app asking, with the engine's record of it if it kept one.
    case closed(PageSessionID?)
}

/// Where a page's DevTools frontend asks to be shown, from its own Dock side setting, as ArcCore's
/// `ArcDevToolsDisplayStyle`.
public enum DevToolsDisplay: Sendable {
    case undocked, left, right, bottom
}

/// A page's DevTools, as ArcCore's `ArcWebContentsDevTools`: the engine's own frontend, which the app shows beside the
/// page or in a window. Observable.
@MainActor
public protocol PageDevTools: AnyObject, Observable {
    /// Nil while closed; set as the frontend opens and whenever its dock side changes.
    var display: DevToolsDisplay? { get }
    /// The frontend's view while it is displayed.
    var view: NSView? { get }
    /// As ADK's: opening lands on Elements every time.
    func setOpen(_ open: Bool)
    /// Elements with the element picker on; never closes.
    func inspect()
    /// Closes while Console shows, else opens on it, as ADK's toggle on the current panel.
    func toggleConsole()
    func toggleNetwork()
    /// Gives the frontend the keyboard once its view is in a window.
    func focus()
}

public enum OpenDisposition: Sendable, Equatable {
    case foregroundTab
    case backgroundTab
    case newWindow
    case popup
    /// As ADK's `splitView`: beside the page that opened it, in the app's split view.
    case splitView

    /// ADK's mapping of an engine's open: a foreground one or a popup, which ADK takes as foreground, while ⌥ is held
    /// by the event being handled, is a split view.
    @MainActor
    public static func withModifiers(_ disposition: OpenDisposition) -> OpenDisposition {
        [.foregroundTab, .popup].contains(disposition) && isOptionHeld ? .splitView : disposition
    }

    /// ADK's mapping of a request the engine asks about: one for the page itself, with no disposition, while ⌥ is held
    /// by the event being handled, is a split view.
    @MainActor
    public static func forRequest(_ disposition: OpenDisposition?) -> OpenDisposition? {
        disposition == nil && isOptionHeld ? .splitView : disposition
    }

    @MainActor
    private static var isOptionHeld: Bool { NSApp.currentEvent?.modifierFlags.contains(.option) == true }
}

/// ADK's `FindInPageDirection`; ADK searches forward for `current`.
public enum FindDirection: Sendable {
    case backward, current, forward
}

/// ADK's `FindInPageResult`: -1 for what the engine doesn't know yet.
public struct FindResult: Sendable, Equatable {
    public var numberOfMatches: Int
    public var activeMatchOrdinal: Int

    public init(numberOfMatches: Int, activeMatchOrdinal: Int) {
        self.numberOfMatches = numberOfMatches
        self.activeMatchOrdinal = activeMatchOrdinal
    }
}

/// Why a page's renderer is gone.
public enum PageCrash: Sendable, Equatable {
    case crashed
    case killed
    case outOfMemory
}

/// Chromium's security level for the page's visible URL.
public enum NavigationResult: Sendable, Equatable {
    case loaded
    case failed
}

/// Arc's `TabTrait`, by its values in the engine.
public enum TabTrait: Int, Sendable {
    case unknown
    case mediaRecording
    case tabCapturing
    case audioPlaying
    case audioMuting
    case bluetoothConnected
    case bluetoothScanActive
    case usbConnected
    case hidConnected
    case serialConnected
    case pipPlaying
    case desktopCapturing
    case vrPresentingInHeadset
    case webRtcConnected

    /// ADK's `traitsPreventingClosing`: a page with one of these is not closed behind the user's back.
    public static let traitsPreventingClosing: Set<TabTrait> = [
        .mediaRecording, .tabCapturing, .audioPlaying, .audioMuting, .pipPlaying, .desktopCapturing,
        .vrPresentingInHeadset, .webRtcConnected,
    ]
}

public enum SecurityLevel: Sendable, Equatable {
    case neutral
    case secure
    case warning
    case dangerous
}
