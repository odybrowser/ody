import AppKit

/// The engine the app programs against. Every call happens on the main thread.
@MainActor
public protocol BrowserApplication: AnyObject {
    /// The filter lists every profile's pages are matched against, each as its text. False when the engine has not
    /// started or could not apply them.
    func setBlockLists(_ texts: [String]) async -> Bool
    /// The hosts whose pages are not filtered, in every profile.
    func setAdBlockExcludedHosts(_ hosts: [String])
    /// Runs the app until it quits and returns the exit code. `ready` runs once, after the engine has started and
    /// before the event loop; the app sets its delegate and opens its windows there.
    func run(ready: @escaping @MainActor () -> Void) -> Int32
    /// As ADK's engine feature for Arc's restore switch: whether a profile's first browser brings its last session's
    /// pages back. Off until set; set it before the first window opens, and again when the switch changes, as Arc
    /// does.
    func setRestoresLastSession(_ restores: Bool)
    /// As ADK's `onFinishedRestoringWindows`: the windows of the last launch are back, and what the engine restored for
    /// a window that isn't goes.
    func finishedRestoringWindows()
    /// As Chrome's quit: each profile's session is saved and closed with the pages it has. Call it once the quit is
    /// certain.
    func saveSessionsForQuit()
    /// Whether the engine has a task manager to show. The name is Arc's; that the stub has none is Ody's own.
    var supportsTaskManager: Bool { get }
    /// As ADK's `showTaskManager`: Chrome's task manager in its own window, or that window brought forward.
    func showTaskManager()
    /// Finishes quitting after the app answered `applicationShouldTerminate` with `.terminateLater`. As Arc's, pages
    /// with unload handlers run them and close, the engine writes what it must keep, and the app exits with its
    /// windows as they are.
    func terminate()
    /// As ADK's "Chromium Engine Version": the release of the Chromium the engine is built on, nil without one.
    var chromiumVersion: String? { get }
    /// As ADK's `BrowserContextID`: the profile's own context, or its incognito one, which shares its preferences
    /// and extensions, reads its history and keeps nothing once its last window has closed. As ADK's download
    /// manager per context, an incognito one's downloads are its own and leave the list with it.
    func browserContext(id: UUID, type: BrowserContextType) -> any BrowserContext
    /// The profiles the engine has, loaded or not, in the engine's own order, as ADK's `allProfiles()`.
    func allProfiles() -> [UUID]
    /// The browsers to import from whose app is installed, as ArcCore's `availableImportSources:`.
    func availableImportSources() async -> [ImportSource]
    /// A source's profiles, as ArcCore's `loadImportSourceProfiles:completion:`. Safari has one, the user's Library.
    /// Firefox's are named as the engine names them: a dash as a space, and no name when Firefox lists one profile.
    func importSourceProfiles(of source: ImportSource) async -> [ImportSourceProfile]
    /// Whether a profile absent from `allProfiles()` is gone. Not for the stub, which lists only the profiles made
    /// through it and may share its data directory with Chromium's, where the app keeps its import records apart.
    var listsEveryProfile: Bool { get }
    /// Asked of the engine each time, as ADK's: the engine owns the name and the app keeps no copy.
    func userVisibleName(of profileID: UUID) -> String?
    /// Loads a new profile with a fresh ID reserved by the caller before the engine registers it.
    func createBrowserContext(id: UUID, userVisibleName: String) async -> Bool
    /// Lets go of the profile's engine objects, then deletes it with its data. True once the deletion is under way;
    /// never for `BrowserProfile.initialID`. The app drops the profile's pages and browsers first.
    func deleteBrowserContext(id: UUID) -> Bool
    /// Binds the app's window to the pages made for its `id`, once. Call it when the window opens.
    func attachWindow(_ window: NSWindow, id: UUID)
    /// Ends the window's remaining pages. Call it when the window closes. Once its pages agreed to leave, each runs
    /// its unload handler first.
    func closeWindow(id: UUID)
    /// Runs the windows' `beforeunload` handlers window by window, as quitting does, and stops at the first that keeps
    /// its page. Every page stays. On true, the windows hold their pages until they close.
    func askToLeave(windowIDs: [UUID]) async -> Bool
    /// As ADK's `didCreateNewBrowser`: a popup browser the engine made itself, as for a page answered `littleWindow`.
    /// It holds its pages until a window claims it with `browser(windowID:type:claiming:)`.
    var createdBrowsers: AsyncStream<CreatedBrowser> { get }
    func cancelLeave(windowIDs: [UUID])
}

/// As ADK's pending browser: one the engine made, waiting for a window.
public struct CreatedBrowser: Sendable, Identifiable {
    public let id: Int32
    public let profileID: UUID
    public let contextType: BrowserContextType

    public init(id: Int32, profileID: UUID, contextType: BrowserContextType) {
        self.id = id
        self.profileID = profileID
        self.contextType = contextType
    }
}

extension BrowserApplication {
    public func browserContext(id: UUID) -> any BrowserContext { browserContext(id: id, type: .normal) }

    public func createBrowserContext(userVisibleName: String) async -> UUID? {
        let id = UUID()
        return await createBrowserContext(id: id, userVisibleName: userVisibleName) ? id : nil
    }
}

/// As ADK's `BrowserContextType`.
public enum BrowserContextType: Hashable, Sendable {
    case normal
    case incognito
}

public enum BrowserProfile {
    /// As ADK's `Profile.initial`: the profile every install has. It can't be deleted.
    public static let initialID = UUID(uuidString: "6B0F3E1A-0A5C-4F7B-9C1D-0A0A0A0A0A01")!
}
