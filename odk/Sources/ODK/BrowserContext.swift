import AppKit

/// A profile's engine side: separate cookies, storage and history.
@MainActor
public protocol BrowserContext: AnyObject {
    var id: UUID { get }
    /// Without an event back, as ADK's: the next `userVisibleName(of:)` reads it.
    func setUserVisibleName(_ name: String)
    /// A page with an `id` of its own in the app's window `windowID`, in the background; nil if the engine can't.
    /// A closed page's `sessionID` brings its history back where it can (`restored`); else the app issues the `load`.
    func makePage(windowID: UUID, restoring sessionID: PageSessionID?) async -> (page: any Page, restored: Bool)?
    /// The settings of `url`'s site that differ from the engine's defaults, in page info's order, as ArcCore's
    /// `getChangedContentSettingsForOrigin:`. Nil until the profile has loaded.
    func changedSiteSettings(for url: URL) -> [SiteSetting]?
    /// For the site's whole origin, without reloading its pages, as Chrome's site settings page sets it.
    func setSiteSetting(_ type: SiteSettingType, to value: SiteSettingValue, for url: URL)
    /// Imports from a source profile inside the engine, as ArcCore's import call, and reports
    /// each category as its delegate does. Bookmarks go to the engine's bookmark store. The stream ends with the
    /// import. While Firefox holds the profile's lock, nothing is read and every category ends with the error "To
    /// finish importing, close all Firefox windows."
    func importData(from source: ImportSourceProfile, categories: ImportCategories) -> AsyncStream<ImportEvent>
    /// The engine's bookmark store, where an import leaves its bookmarks for the app to pick from, as ArcCore's
    /// `getImportedBookmarksTree:`.
    func importedBookmarksTree() async -> [BookmarkTreeNode]
    /// Empties the engine's bookmark store, as ArcCore's `clearBookmarks`.
    func clearBookmarks()
    /// Imports a passwords CSV into the profile's password store, as ArcCore's `importPasswords:`. Ody's own: it
    /// reports how the import ended, and a saved password stays when the file has another for it.
    func importPasswords(from file: URL) async -> PasswordsImportResult
    /// The engine's history text search, newest first, as ADK's history query with a search text and a result limit.
    /// It matches words of a page's URL and title, so a host can find another site's page.
    func history(matching text: String, maxResults: Int) async -> [HistoryEntry]
    /// The engine's most visited pages as it has them cached, in its order, as ADK's top sites from history. An
    /// incognito context has none.
    func mostVisitedSites() async -> [MostVisitedSite]
    /// The engine's engagement score of each HTTP and HTTPS origin, as ADK's site engagement details.
    func siteEngagementScores() async -> [URL: Double]
    /// An HTTPS document loaded with this profile's browser session. The response includes the final URL after redirects.
    func loadDocument(at url: URL) async -> ProfileDocument?
    /// The icon the profile's favicon service keeps for a page, nil when it has none.
    func favicon(forPageAt url: URL) async -> NSImage?
    /// As ADK's download manager for the context: one per profile, alive as long as it.
    var downloads: any Downloads { get }
    /// As ArcCore's `ArcBrowserContextPreferences`: one per profile, kept current by the engine.
    var preferences: any BrowserContextPreferences { get }
    /// Chromium's omnibox for this profile. ArcCore keeps one per window.
    func makeAutocomplete() -> any Autocomplete
    /// As ArcCore's `ArcBrowserContextExtensions`: one per profile, kept current by the engine.
    var extensions: any Extensions { get }
    /// The app window's side in this profile, as ADK's `Browser`: one per window and profile, alive while the app
    /// holds it. As ADK's `ensureBrowserCreated`, a window asks for one in each profile as it appears: the engine's
    /// browser is made then, and a profile's first starts the restore of its last session. As ADK's
    /// `createBrowserIfNeeded` on a pending browser, a `created` one becomes the window's instead, and its pages come as
    /// `opened` events.
    func browser(windowID: UUID, type: BrowserType, claiming created: CreatedBrowser.ID?) -> any Browser
}

/// As ADK's browser type: a little window's browser is the engine's popup, which holds its pages like any other and
/// never comes back with a session.
public enum BrowserType: Sendable {
    case normal
    case popup
}

extension BrowserContext {
    public func browser(windowID: UUID, type: BrowserType) -> any Browser {
        browser(windowID: windowID, type: type, claiming: nil)
    }
}

public struct ProfileDocument: Sendable {
    public let url: URL
    public let status: Int
    public let body: Data

    public init(url: URL, status: Int, body: Data) {
        self.url = url
        self.status = status
        self.body = body
    }
}

public struct HistoryEntry: Sendable, Equatable {
    public let url: URL
    public let title: String
    public let visitTime: Date?

    public init(url: URL, title: String, visitTime: Date? = nil) {
        self.url = url
        self.title = title
        self.visitTime = visitTime
    }
}

/// As ADK's `MostVisitedURL`.
public struct MostVisitedSite: Sendable, Hashable {
    public let url: URL
    public let title: String

    public init(url: URL, title: String) {
        self.url = url
        self.title = title
    }
}

/// The settings page info lists on macOS, in its order, as ADK's `ArcContentSettingsType`.
public enum SiteSettingType: Int, Sendable, CaseIterable {
    case geolocation, geolocationWithOptions, camera, cameraPanTiltZoom, microphone, sensors, notifications
    case javascript, images, popups, windowManagement, ads, backgroundSync, sound, automaticDownloads, midiSysex
    case clipboardReadWrite, usbGuard, hidGuard, serialGuard, fileSystemWriteGuard, localFonts, bluetoothGuard
    case bluetoothScanning, handTracking, vr, ar, idleDetection, federatedIdentityAPI, automaticPictureInPicture
    case capturedSurfaceControl, automaticFullscreen, keyboardLock, pointerLock, webAppInstallation, localNetwork
    case loopbackNetwork
}

/// Chromium's `ContentSetting`; `default` resets the site's own value.
public enum SiteSettingValue: Int, Sendable {
    case `default`, allow, block, ask, sessionOnly
}

public struct SiteSetting: Sendable, Equatable {
    public let type: SiteSettingType
    public var value: SiteSettingValue

    public init(type: SiteSettingType, value: SiteSettingValue) {
        self.type = type
        self.value = value
    }
}
