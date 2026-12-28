import AppKit
import Foundation
import ODK
import ODYCore

/// The live engine: Chromium through OdyCore inside the app bundle's framework. Chromium's run loop drives AppKit.
@MainActor
public final class ChromiumBrowserApplication: BrowserApplication {
    private let arguments: [String]
    private var engine: ODYEngine?
    private var contexts: [ContextKey: ChromiumBrowserContext] = [:]
    /// As ADK's `deletedProfiles`: Chromium still lists a profile until it has unloaded it.
    private var deletedProfiles: Set<UUID> = []
    public let createdBrowsers: AsyncStream<CreatedBrowser>
    private let engineDelegate = EngineDelegate()
    public let chromiumVersion =
        Bundle.main.privateFrameworksURL.flatMap {
            Bundle(url: $0.appendingPathComponent("Chromium Framework.framework"))
        }?
        .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    public init(userDataDirectory: URL) {
        let created: AsyncStream<CreatedBrowser>.Continuation
        (createdBrowsers, created) = AsyncStream<CreatedBrowser>.makeStream()
        engineDelegate.created = { created.yield($0) }
        arguments = CommandLine.arguments + ["--user-data-dir=\(userDataDirectory.path)"]
    }

    public func run(ready: @escaping @MainActor () -> Void) -> Int32 {
        let start = Start(application: self, ready: ready)
        let context = Unmanaged.passRetained(start).toOpaque()
        defer { Unmanaged<Start>.fromOpaque(context).release() }
        var argv: [UnsafePointer<CChar>?] = arguments.map { UnsafePointer(strdup($0)) } + [nil]
        let callback: ODYCoreReadyCallback = { context, engine in
            let start = Unmanaged<Start>.fromOpaque(context!).takeUnretainedValue()
            MainActor.assumeIsolated { start.engineDidStart(engine) }
        }
        return argv.withUnsafeMutableBufferPointer { argv in
            ODYCoreMain(Int32(arguments.count), argv.baseAddress!, callback, context)
        }
    }

    public func setBlockLists(_ texts: [String]) async -> Bool {
        guard let engine else { return false }
        return await withCheckedContinuation { continuation in
            engine.setBlockLists(texts) { continuation.resume(returning: $0) }
        }
    }

    public func setAdBlockExcludedHosts(_ hosts: [String]) { engine?.setAdBlockExcludedHosts(hosts) }
    public func setRestoresLastSession(_ restores: Bool) { engine?.setRestoresLastSession(restores) }
    public func finishedRestoringWindows() { engine?.finishedRestoringWindows() }
    public func saveSessionsForQuit() { engine?.saveSessionsForQuit() }
    public let supportsTaskManager = true
    public func showTaskManager() { engine?.showTaskManager() }

    public func terminate() {
        guard let engine else { return NSApplication.shared.reply(toApplicationShouldTerminate: true) }
        engine.shutDown(forQuit: { NSApplication.shared.reply(toApplicationShouldTerminate: true) })
    }

    public func browserContext(id: UUID, type: BrowserContextType) -> any BrowserContext {
        let key = ContextKey(id: id, type: type)
        if let context = contexts[key] { return context }
        let parent = type == .incognito ? browserContext(id: id, type: .normal) as? ChromiumBrowserContext : nil
        let context = ChromiumBrowserContext(
            id: id, sharingWith: parent,
            profile: { [weak self] in
                self?.engine?.profile(withIdentifier: id.uuidString, incognito: type == .incognito)
            })
        contexts[key] = context
        return context
    }

    private struct ContextKey: Hashable {
        let id: UUID
        let type: BrowserContextType
    }

    public let listsEveryProfile = true

    public func allProfiles() -> [UUID] {
        attributes.compactMap { UUID(uuidString: $0.identifier) }.filter { !deletedProfiles.contains($0) }
    }

    public func userVisibleName(of profileID: UUID) -> String? {
        attributes.first { UUID(uuidString: $0.identifier) == profileID }?.name
    }

    private var attributes: [ODYProfileAttributes] { engine?.availableProfileAttributes() ?? [] }

    public func availableImportSources() async -> [ImportSource] {
        guard let engine else { return [] }
        return await withCheckedContinuation { continuation in
            engine.availableImportSources { sources in
                let sources = MainActor.assumeIsolated {
                    sources.compactMap { source in
                        ImportSource.Browser(rawValue: source.type).map {
                            ImportSource(id: source.sourceID, browser: $0, app: URL(fileURLWithPath: source.appPath))
                        }
                    }
                }
                continuation.resume(returning: sources)
            }
        }
    }

    public func importSourceProfiles(of source: ImportSource) async -> [ImportSourceProfile] {
        guard let engine else { return [] }
        return await withCheckedContinuation { continuation in
            engine.loadImportSourceProfiles(source.id) { profiles in
                let profiles = MainActor.assumeIsolated {
                    profiles.compactMap { profile in
                        ImportSource.Browser(rawValue: profile.type).map {
                            ImportSourceProfile(
                                name: profile.name, accountName: profile.profileName, browser: $0,
                                path: URL(fileURLWithPath: profile.sourcePath, isDirectory: true),
                                supportedCategories: ImportCategories(rawValue: profile.supportedCategories.rawValue))
                        }
                    }
                }
                continuation.resume(returning: profiles)
            }
        }
    }

    public func createBrowserContext(id: UUID, userVisibleName: String) async -> Bool {
        guard let engine else { return false }
        return await withCheckedContinuation { continuation in
            engine.createProfile(withIdentifier: id.uuidString, name: userVisibleName) {
                continuation.resume(returning: $0)
            }
        }
    }

    public func deleteBrowserContext(id: UUID) -> Bool {
        guard id != BrowserProfile.initialID, let engine else { return false }
        contexts = contexts.filter { $0.key.id != id }
        guard engine.deleteProfile(withIdentifier: id.uuidString) else { return false }
        deletedProfiles.insert(id)
        return true
    }

    public func attachWindow(_ window: NSWindow, id: UUID) {
        engine?.attach(window, withIdentifier: id.uuidString)
    }

    public func closeWindow(id: UUID) {
        engine?.closeWindow(withIdentifier: id.uuidString)
    }

    public func askToLeave(windowIDs: [UUID]) async -> Bool {
        guard let engine else { return true }
        return await withCheckedContinuation { continuation in
            engine.askToLeaveWindows(withIdentifiers: windowIDs.map(\.uuidString)) {
                continuation.resume(returning: $0)
            }
        }
    }

    public func cancelLeave(windowIDs: [UUID]) {
        engine?.cancelLeaveWindows(withIdentifiers: windowIDs.map(\.uuidString))
    }

    @MainActor
    private final class Start {
        let application: ChromiumBrowserApplication
        let ready: @MainActor () -> Void

        init(application: ChromiumBrowserApplication, ready: @escaping @MainActor () -> Void) {
            self.application = application
            self.ready = ready
        }

        func engineDidStart(_ engine: ODYEngine) {
            application.engine = engine
            application.engine?.delegate = application.engineDelegate
            ready()
        }
    }
}

@MainActor
private final class EngineDelegate: NSObject, ODYEngineDelegate {
    var created: (CreatedBrowser) -> Void = { _ in }

    func engineDidCreateBrowser(_ browserIdentifier: Int32, profileIdentifier: String, incognito: Bool) {
        guard let profileID = UUID(uuidString: profileIdentifier) else { return }
        created(
            CreatedBrowser(id: browserIdentifier, profileID: profileID, contextType: incognito ? .incognito : .normal))
    }
}

@MainActor
final class ChromiumBrowserContext: BrowserContext {
    let id: UUID
    private let profile: @MainActor () -> ODYProfile?
    private let parent: ChromiumBrowserContext?
    private lazy var chromiumDownloads = ChromiumDownloads(core: profile()?.downloads)
    var downloads: any Downloads { chromiumDownloads }
    private lazy var chromiumPreferences = ChromiumPreferences(core: profile()?.preferences)
    var preferences: any BrowserContextPreferences { parent?.preferences ?? chromiumPreferences }
    private lazy var chromiumExtensions = ChromiumExtensions(core: profile()?.extensions, profileID: id)
    var extensions: any Extensions { parent?.extensions ?? chromiumExtensions }
    /// Weakly, as ADK's `browsers`: the window that asked holds its browser.
    private var browsers: [UUID: WeakBrowser] = [:]

    init(id: UUID, sharingWith parent: ChromiumBrowserContext?, profile: @escaping @MainActor () -> ODYProfile?) {
        self.id = id
        self.parent = parent
        self.profile = profile
    }

    func makePage(windowID: UUID, restoring sessionID: PageSessionID?) async -> (page: any Page, restored: Bool)? {
        guard let profile = profile() else { return nil }
        let delegate = PageDelegate()
        let created = CreatedPage()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            profile.createPage(
                inWindow: windowID.uuidString, restoringSessionID: sessionID?.rawValue ?? -1, delegate: delegate
            ) { page, restored in
                MainActor.assumeIsolated {
                    created.page = page
                    created.restored = restored
                }
                continuation.resume()
            }
        }
        guard let page = created.page else { return nil }
        return (ChromiumPage(id: UUID(), page: page, delegate: delegate), created.restored)
    }

    func makeAutocomplete() -> any Autocomplete {
        ChromiumAutocomplete(core: profile()?.makeAutocomplete())
    }

    func setUserVisibleName(_ name: String) { profile()?.setUserVisibleName(name) }

    func browser(windowID: UUID, type: BrowserType, claiming created: CreatedBrowser.ID?) -> any Browser {
        if let browser = browsers[windowID]?.browser { return browser }
        let browser = ChromiumBrowser(profile: profile(), windowID: windowID, type: type, claiming: created)
        browsers = browsers.filter { $0.value.browser != nil }
        browsers[windowID] = WeakBrowser(browser: browser)
        return browser
    }

    func changedSiteSettings(for url: URL) -> [SiteSetting]? {
        profile()?.changedSiteSettings(for: url)?.compactMap { setting in
            guard let type = SiteSettingType(rawValue: setting.type) else { return nil }
            return SiteSetting(type: type, value: SiteSettingValue(rawValue: setting.value) ?? .default)
        }
    }

    func setSiteSetting(_ type: SiteSettingType, to value: SiteSettingValue, for url: URL) {
        profile()?.setSiteSetting(type.rawValue, to: value.rawValue, for: url)
    }

    func importData(from source: ImportSourceProfile, categories: ImportCategories) -> AsyncStream<ImportEvent> {
        AsyncStream { continuation in
            guard let profile = profile() else {
                continuation.yield(.ended(error: "The profile is unavailable."))
                return continuation.finish()
            }
            profile.importFromProfile(
                atPath: source.path.path, sourceType: source.browser.rawValue,
                categories: ODYImportCategory(rawValue: categories.rawValue),
                delegate: ImportDelegate(continuation))
        }
    }

    func importedBookmarksTree() async -> [BookmarkTreeNode] {
        guard let profile = profile() else { return [] }
        return await withCheckedContinuation { continuation in
            profile.getImportedBookmarksTree { nodes in
                continuation.resume(returning: MainActor.assumeIsolated { nodes.map(BookmarkTreeNode.init(core:)) })
            }
        }
    }

    func clearBookmarks() {
        profile()?.clearBookmarks()
    }

    func importPasswords(from file: URL) async -> PasswordsImportResult {
        guard let profile = profile() else { return .profileUnavailable }
        return await withCheckedContinuation { continuation in
            profile.importPasswords(file.path) {
                continuation.resume(returning: PasswordsImportResult(rawValue: $0.rawValue) ?? .unreadable)
            }
        }
    }

    func history(matching text: String, maxResults: Int) async -> [HistoryEntry] {
        guard let profile = profile() else { return [] }
        return await withCheckedContinuation { continuation in
            profile.queryHistory(withSearchText: text, maxResults: maxResults) { entries in
                let entries = MainActor.assumeIsolated {
                    entries.compactMap { entry in
                        URL(string: entry.url).map {
                            HistoryEntry(url: $0, title: entry.title, visitTime: entry.visitTime)
                        }
                    }
                }
                continuation.resume(returning: entries)
            }
        }
    }

    func mostVisitedSites() async -> [MostVisitedSite] {
        guard let profile = profile() else { return [] }
        return await withCheckedContinuation { continuation in
            profile.getTopSites { sites in
                let sites = MainActor.assumeIsolated {
                    sites.compactMap { site in
                        URL(string: site.url).map { MostVisitedSite(url: $0, title: site.title) }
                    }
                }
                continuation.resume(returning: sites)
            }
        }
    }

    func siteEngagementScores() async -> [URL: Double] {
        guard let profile = profile() else { return [:] }
        return await withCheckedContinuation { continuation in
            profile.getAllSiteEngagementDetails { details in
                let scores = MainActor.assumeIsolated {
                    details.reduce(into: [URL: Double]()) { scores, detail in
                        if let origin = URL(string: detail.origin) { scores[origin] = detail.score }
                    }
                }
                continuation.resume(returning: scores)
            }
        }
    }

    func loadDocument(at url: URL) async -> ProfileDocument? {
        guard let profile = profile() else { return nil }
        return await withCheckedContinuation { continuation in
            profile.loadDocument(at: url) { finalURL, status, body in
                guard let url = URL(string: finalURL), status > 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: ProfileDocument(url: url, status: status, body: body ?? Data()))
            }
        }
    }

    func favicon(forPageAt url: URL) async -> NSImage? {
        guard let profile = profile() else { return nil }
        let icon = FoundIcon()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            profile.favicon(forPageURL: url.absoluteString) { image in
                MainActor.assumeIsolated { icon.image = image }
                continuation.resume()
            }
        }
        return icon.image
    }
}

private struct WeakBrowser {
    weak var browser: ChromiumBrowser?
}

extension BookmarkTreeNode {
    @MainActor
    fileprivate init(core node: ODYBookmarkTreeNode) {
        self.init(
            title: node.title, url: node.url.flatMap(URL.init(string:)), isFolder: node.isFolder,
            children: node.children.map(BookmarkTreeNode.init(core:)))
    }
}

@MainActor
private final class ImportDelegate: NSObject, ODYImportDelegate {
    private let events: AsyncStream<ImportEvent>.Continuation

    init(_ events: AsyncStream<ImportEvent>.Continuation) {
        self.events = events
    }

    func didImportCategoryStart(_ category: ODYImportCategory) {
        events.yield(.categoryStarted(ImportCategories(rawValue: category.rawValue)))
    }

    func didImportCategoryEnd(_ category: ODYImportCategory, error: String?) {
        events.yield(.categoryEnded(ImportCategories(rawValue: category.rawValue), error: error))
    }

    func didImportEnd(_ error: String?) {
        events.yield(.ended(error: error))
        events.finish()
    }
}

@MainActor
private final class FoundIcon {
    var image: NSImage?
}

@MainActor
private final class CreatedPage {
    var page: ODYPage?
    var restored = false
}
