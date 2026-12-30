import AppKit
import ODK
import OdyAdBlocker
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyUpdates

@MainActor
final class ApplicationDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSWindowRestoration {
    typealias Restoration = (
        id: UUID, animation: WindowInitialAnimation?, completion: (NSWindow?, (any Error)?) -> Void
    )

    let app: ApplicationScope
    let windows: BrowserWindows
    let launch: StorageLaunch
    let autoArchive: AutoArchive
    var mainMenu: MainMenu?
    weak var importWindow: NSWindow?
    lazy var restoreData = RestoreDataController(
        source: { [storage = app.storage] in storage.restoreData }
    ) { ApplicationRelaunch.relaunch() }
    lazy var settings = SettingsWindowController(
        engine: engine, features: app.features, clients: app.settingsClients,
        openSettings: { [weak self] in self?.openSettings($0, in: ProfileID($1)) },
        openHelp: { [weak self] in self?.openHelp($0) }, createProfile: { [weak self] in self?.createProfile() },
        frontProfile: { [weak self] in self?.windows.front.first?.shownProfile?.rawValue })
    var globalHotkey: GlobalHotkeyManager?
    var macLifecycle: MacLifecycle?
    lazy var unattendedRestart = UnattendedRestart(updates: updates) { [weak self] in
        await self?.unattendedRestartFacts()
            ?? UnattendedRestartFacts(
                pagePreventsClosing: true, incognitoPagesOpen: false, dialogVisible: false, downloadsRunning: false,
                secondsSinceInput: 0, isOnline: false)
    }
    var askingToQuit = false
    lazy var quit = makeQuit()
    var quitScheduled = false
    let quitPeeks = QuitPeekArchive()
    let quitFailure = QuitFailurePrompt()
    let storageNotice = StorageNoticePrompt()
    let quitDownloads = QuitDownloadsPrompt()
    private var isLaunching = true
    private var pendingLinks: [URL] = []
    private var pendingRestorations: [Restoration] = []
    private static var current: ApplicationDelegate?

    var engine: any BrowserApplication { app.engine }
    var updates: SoftwareUpdate { app.features.updates }

    static func start(app: ApplicationScope, launch: StorageLaunch, incognitoDisabled: Bool) {
        let delegate = ApplicationDelegate(app: app, launch: launch, incognitoDisabled: incognitoDisabled)
        current = delegate
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        let menu = MainMenu()
        delegate.mainMenu = menu
        menu.install(in: application, keyBindings: app.keyBindings) { [stores = app.stores] in
            stores.directory.references.compactMap { stores.store($0.context)?.space($0.space)?.name }
        }
    }

    private init(app: ApplicationScope, launch: StorageLaunch, incognitoDisabled: Bool) {
        self.app = app
        self.launch = launch
        windows = BrowserWindows(app: app, incognitoDisabled: incognitoDisabled)
        autoArchive = AutoArchive(
            stores: app.stores, storage: app.storage.coordinator, host: StoreAutoArchiveHost(app: app))
        super.init()
        app.didCreateProfile = { [weak self] in self?.settings.profileCreated($0.rawValue) }
        app.showShortcut = { [weak self] in self?.settings.showShortcuts(selecting: $0) }
        app.showSettings = { [weak self] in self?.settings.showPane($0, showAirTrafficControl: $1) }
        app.openChromiumSettings = { [weak self] in self?.openSettings($0, in: $1) }
        app.downloads.start()
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        AppAppearance.restore()
        RestoreWindowsPreference.registerAtLaunch()
        LittleBrowserPreferences.register()
        engine.setRestoresLastSession(RestoreWindowsPreference.restoresLastSession)
    }

    static func restoreWindow(
        withIdentifier identifier: NSUserInterfaceItemIdentifier, state: NSCoder,
        completionHandler: @escaping (NSWindow?, (any Error)?) -> Void
    ) {
        guard let current, let id = UUID(uuidString: identifier.rawValue) else { return completionHandler(nil, nil) }
        guard
            LittleRestoring.restores(
                isLittle: state.decodeBool(forKey: WindowRestorationKeys.isLittle),
                afterAutomaticUpdate: SoftwareUpdate.launchFollowsAutomaticUpdate)
        else {
            NSLog("Ody: Little Ody window %@ will not be restored.", id.uuidString)
            return completionHandler(nil, nil)
        }
        NSApplication.shared.extendStateRestoration()
        let keys = [WindowRestorationKeys.isMiniaturized, WindowRestorationKeys.isFullscreen]
        let shimmers = keys.allSatisfy { state.containsValue(forKey: $0) && !state.decodeBool(forKey: $0) }
        current.pendingRestorations.append((id, shimmers ? .shimmer : nil, completionHandler))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        app.adBlocker.start()
        finishLaunching()
    }

    private func finishLaunching() {
        isLaunching = false
        SiteSearchMigrations.seedOnce(in: engine)
        connectStorageNotice()
        restoreWindows()
        engine.finishedRestoringWindows()
        app.storage.sessions.finishRegistration()
        updates.quit = { [weak self] in self?.terminateFromRunLoop() }
        updates.relaunch = { ApplicationRelaunch.startHelper() }
        app.analytics.start(launch.enrollment(before: SoftwareUpdate.buildBeforeLaunch))
        updates.setUp()
        macLifecycle = MacLifecycle { [weak self] in self?.unattendedRestart.userWasAway() }
        let offerImport = pendingLinks.isEmpty && launch.fresh && ArcImport.isAvailable
        windows.openExternal(pendingLinks)
        pendingLinks.removeAll()
        autoArchive.start()
        app.optimizer.start()
        globalHotkey = GlobalHotkeyManager(keyBindings: app.keyBindings) { [weak self] in
            self?.windows.openLittle(.globalHotkey, profile: nil)
        }
        Task { [weak self, engine] in
            for await created in engine.createdBrowsers {
                guard let self else { continue }
                let profile = ProfileID(created.profileID)
                if created.contextType == .incognito {
                    let request = WindowRequest(kind: .incognito, profile: profile, isEmpty: true, claiming: created)
                    windows.open(request)?.bringToFront()
                } else {
                    windows.openLittle(.browserPopup, profile: profile, claiming: created)
                }
            }
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        if !launch.quarantined.isEmpty {
            perform(#selector(warnAboutQuarantine), with: nil, afterDelay: 1)
        } else {
            ApplicationLaunch.warn(about: [])
            if offerImport { importBrowserData(nil) }
        }
    }

    private func restoreWindows() {
        let restoring = pendingRestorations
        pendingRestorations.removeAll()
        let saved = app.storage.application.records.windows
        for (id, animation, completion) in restoring {
            let window = saved[WindowID(id)].flatMap {
                windows.open(WindowRequest(restoring: $0, animation: animation))?.window
            }
            completion(window, nil)
            NSApplication.shared.completeStateRestoration()
        }
        let defaults = UserDefaults.standard
        if windows.controllers.isEmpty, !defaults.bool(forKey: RestoreWindowsPreference.throughAppKitKey) {
            for window in saved.values.sorted(by: { "\($0.id)" < "\($1.id)" }) where window.kind != .little {
                windows.open(WindowRequest(restoring: window))
            }
        }
        let latest: (SavedWindow) -> Date = { $0.recency.values.compactMap(\.latest).max() ?? .distantPast }
        for window in saved.values.sorted(by: { latest($0) < latest($1) }) where app.windows.scope(window.id) == nil {
            app.storage.closedWindows.setAside(window.id)
        }
        if windows.controllers.isEmpty { windows.openRegular(WindowRequest(isEmpty: true))?.switching.showFirst() }
        defaults.set(true, forKey: RestoreWindowsPreference.throughAppKitKey)
    }

    @objc private func warnAboutQuarantine() {
        ApplicationLaunch.warn(about: launch.quarantined)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        openExternal(urls.filter(Self.isExternalLink))
    }

    func application(
        _ application: NSApplication, continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any NSUserActivityRestoring]) -> Void
    ) -> Bool {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb, let url = userActivity.webpageURL,
            Self.isExternalLink(url)
        else { return false }
        openExternal([url])
        return true
    }

    private static func isExternalLink(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased()) && url.host != nil
    }

    private func openExternal(_ links: [URL]) {
        if isLaunching { pendingLinks.append(contentsOf: links) } else { windows.openExternal(links) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !isLaunching && !hasVisibleWindows && windows.controllers.isEmpty { windows.openRegular() }
        return true
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "New Window", action: #selector(createNewWindow), keyEquivalent: "")
        if !windows.incognitoDisabled {
            menu.addItem(
                withTitle: "New Incognito Window", action: #selector(createNewIncognitoWindow), keyEquivalent: "")
        }
        menu.addItem(withTitle: "Show Little Ody Windows", action: #selector(showAllLittleWindows), keyEquivalent: "")
        menu.addItem(withTitle: "Close Little Ody Windows", action: #selector(closeAllLittleWindows), keyEquivalent: "")
        return menu
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
