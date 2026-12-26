import AppKit
import Network
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class ApplicationDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation, NSWindowRestoration {
    private let engine: any BrowserApplication
    private let incognitoDisabled: Bool
    private let runtime: PageRuntime
    private let store: SidebarStore
    private var assembly: LegacyApplicationAssembly?
    private let candidate: CandidateModel?
    private let downloads: DownloadsController
    private let downloadEvents: EngineDownloadEvents
    private let pictureInPicture: PictureInPicture
    private var windows: [BrowserWindowController] = []
    private var mainMenu: MainMenu?
    private weak var importWindow: NSWindow?
    private lazy var restoreData = RestoreDataController(
        source: { [store, candidate] in candidate?.storage.restoreData ?? store.restoreData }
    ) { Self.relaunch() }
    private lazy var settings = SettingsWindowController(
        engine: engine, store: store, softwareUpdate: softwareUpdate,
        openSettings: { [weak self] in self?.openSettings($0, in: $1) },
        openHelp: { [weak self] in self?.openHelp($0) }, createProfile: { [weak self] in self?.createProfile() },
        frontProfile: { [weak self] in self?.frontWindows.first?.space?.profileID })
    private var globalHotkey: GlobalHotkeyManager?
    private let softwareUpdate = SoftwareUpdate(client: .live()) { ApplicationDelegate.relaunch() }
    private var macLifecycle: MacLifecycle?
    private var autoUpdateCheck: Task<Void, Never>?
    private let spaceNamesWithMissingProfiles: [String]
    private var askingToQuit = false
    private lazy var quit = makeQuit()
    private var quitScheduled = false
    private var peeksArchivedForQuit = PeekArchiveCapture()
    private let quitFailure = QuitFailurePrompt()
    private let quitDownloads = QuitDownloadsPrompt()
    private var isLaunching = true
    private var pendingLinks: [URL] = []
    private var pendingRestorations:
        [(id: UUID, animation: WindowInitialAnimation?, completion: (NSWindow?, (any Error)?) -> Void)] = []
    private static var current: ApplicationDelegate?
    static let restoresWindowsThroughAppKitKey = "restoresWindowsThroughAppKit"

    static func start(engine: any BrowserApplication, recovery: ImportRecoveryFiles, incognitoDisabled: Bool) {
        let delegate = ApplicationDelegate(engine: engine, recovery: recovery, incognitoDisabled: incognitoDisabled)
        current = delegate
        let application = NSApplication.shared
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        let menu = MainMenu()
        delegate.mainMenu = menu
        menu.install(in: application, store: delegate.store)
    }

    private init(engine: any BrowserApplication, recovery: ImportRecoveryFiles, incognitoDisabled: Bool) {
        self.engine = engine
        self.incognitoDisabled = incognitoDisabled
        runtime = PageRuntime(engine: ODKEngine(engine))
        store = SidebarStore(
            directory: AppEngine.dataDirectory, engine: engine, recovery: recovery, runtime: runtime)
        spaceNamesWithMissingProfiles = store.resetMissingProfiles(in: engine)
        store.handProfileNames(to: engine)
        candidate = CandidateModel.make(from: store, engine: engine)
        downloadEvents = EngineDownloadEvents(engine: engine)
        downloads = DownloadsController(
            dependencies: .engine(engine, events: downloadEvents) { [store] in store.state.profiles.map(\.id) })
        pictureInPicture = PictureInPicture(store: store)
        super.init()
        LegacyPageRouting.install(on: runtime, store: store, pictureInPicture: pictureInPicture)
        assembly = LegacyApplicationAssembly(store: store, engine: engine) { [weak self] in
            self?.frontWindows.first?.space?.profileID
        }
        store.didCreateProfile = { [weak self] in self?.settings.profileCreated($0) }
        store.showShortcut = { [weak self] in self?.settings.showShortcuts(selecting: $0) }
        downloads.start()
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
                isLittle: state.decodeBool(forKey: BrowserWindowController.isLittleArcKey),
                afterAutomaticUpdate: SoftwareUpdate.launchFollowsAutomaticUpdate)
        else {
            NSLog("Ody: Little Ody window %@ will not be restored.", id.uuidString)
            return completionHandler(nil, nil)
        }
        NSApplication.shared.extendStateRestoration()
        current.pendingRestorations.append((id, initialAnimation(restoring: state), completionHandler))
    }

    private static func initialAnimation(restoring state: NSCoder) -> WindowInitialAnimation? {
        let keys = [BrowserWindowController.isMiniaturizedKey, BrowserWindowController.isFullscreenKey]
        return keys.allSatisfy { state.containsValue(forKey: $0) && !state.decodeBool(forKey: $0) } ? .shimmer : nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            await store.adBlocker.start()
            finishLaunching()
        }
    }

    private func finishLaunching() {
        isLaunching = false
        SiteSearchMigrations.seedOnce(in: engine)
        let saved = store.savedWindows
        let restoring = pendingRestorations
        pendingRestorations.removeAll()
        for (id, animation, completion) in restoring {
            let window = saved.first { $0.id == id }.flatMap {
                openWindow(restoring: $0, initialAnimation: animation).window
            }
            completion(window, nil)
            NSApplication.shared.completeStateRestoration()
        }
        let defaults = UserDefaults.standard
        if windows.isEmpty {
            let standard = saved.filter { $0.style.sidebarContext != nil }
            if defaults.bool(forKey: Self.restoresWindowsThroughAppKitKey) || standard.isEmpty {
                openWindow(empty: true).showFirst()
            } else {
                standard.forEach { openWindow(restoring: $0) }
            }
        }
        defaults.set(true, forKey: Self.restoresWindowsThroughAppKitKey)
        engine.finishedRestoringWindows()
        candidate?.storage.sessions.finishRegistration()
        softwareUpdate.setUp()
        macLifecycle = MacLifecycle { [weak self] in self?.inactiveLengthSatisfiedForAutoUpdate() }
        let offerImport = pendingLinks.isEmpty && !store.hasSavedSidebar && ArcImport.isAvailable
        openExternalLinks(pendingLinks)
        pendingLinks.removeAll()
        store.startAutoArchive()
        store.startLittleAutoArchive()
        #if DEBUG
            candidate?.rehearse(legacy: store, shell: rehearsalShell)
        #endif
        globalHotkey = GlobalHotkeyManager(keyBindings: store.keyBindings) { [weak self] in
            self?.createOrFocusLittleWindow(.globalHotkey, profileID: nil)
        }
        Task { [weak self, engine] in
            for await created in engine.createdBrowsers {
                guard let self else { continue }
                if created.contextType == .incognito {
                    openWindow(
                        style: .standard(sidebarContext: .incognito), profileID: created.profileID, empty: true,
                        claiming: created
                    ).bringToFront()
                } else {
                    createOrFocusLittleWindow(.browserPopup, profileID: created.profileID, claiming: created)
                }
            }
        }
        NSApplication.shared.activate(ignoringOtherApps: true)
        if !spaceNamesWithMissingProfiles.isEmpty {
            perform(#selector(warnAboutMissingProfiles), with: nil, afterDelay: 1)
        } else if offerImport {
            importBrowserData(nil)
        }
    }

    @objc private func warnAboutMissingProfiles() {
        MissingProfileAlert.show(for: spaceNamesWithMissingProfiles)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let links = urls.filter { ["http", "https"].contains($0.scheme?.lowercased()) && $0.host != nil }
        if isLaunching { pendingLinks.append(contentsOf: links) } else { openExternalLinks(links) }
    }

    private func openExternalLinks(_ links: [URL]) {
        let (little, routed) = (
            links.filter(store.routesToLittleWindow), links.filter { !store.routesToLittleWindow($0) }
        )
        for url in little {
            createOrFocusLittleWindow(
                .externalLink(url), profileID: LittleBrowserPreferences.preferredProfile(for: url))
        }
        guard !routed.isEmpty else { return }
        let front = frontWindows.first { $0.sidebarContext == .global } ?? openWindow(empty: true)
        for url in routed {
            front.openRoutedLink(url, in: store.routedSpace(for: url, recent: front.selectedSpaceID))
        }
        front.bringToFront()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !isLaunching && !hasVisibleWindows && windows.isEmpty { openWindow() }
        return true
    }

    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "New Window", action: #selector(createNewWindow), keyEquivalent: "")
        if !incognitoDisabled {
            menu.addItem(
                withTitle: "New Incognito Window", action: #selector(createNewIncognitoWindow), keyEquivalent: "")
        }
        menu.addItem(withTitle: "Show Little Ody Windows", action: #selector(showAllLittleWindows), keyEquivalent: "")
        menu.addItem(withTitle: "Close Little Ody Windows", action: #selector(closeAllLittleWindows), keyEquivalent: "")
        return menu
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        quitScheduled = false
        guard !quit.isActive else { return .terminateCancel }
        Task {
            if await quit.request() == true {
                engine.terminate()
            } else {
                sender.reply(toApplicationShouldTerminate: false)
            }
        }
        return .terminateLater
    }

    private func makeQuit() -> QuitCoordinator {
        QuitCoordinator(
            dependencies: QuitDependencies(
                quitRequested: { [softwareUpdate] in softwareUpdate.applicationWasAskedToQuit() },
                confirmsCancellingDownloads: { [weak self] in await self?.confirmsCancellingDownloads() ?? true },
                flush: { [store, candidate] in
                    let saved = store.flush()
                    return (candidate?.storage.captureAndFlush() ?? true) && saved
                },
                askToLeave: { [runtime] in await runtime.askToLeaveForQuit() },
                leaveCoversEveryPage: { [runtime] in runtime.leaveCoversEveryPage },
                stayed: { [softwareUpdate] in softwareUpdate.updateRelaunchCancelled() },
                captureFinalState: { [weak self] in self?.archivePeeksForQuit() },
                discardFinalState: { [weak self] in self?.takeBackPeeksArchivedForQuit() },
                resolve: { [quitFailure] in await quitFailure.resolve($0) },
                cancelLeave: { [runtime] in runtime.cancelLeaveForQuit() },
                commit: { [weak self] in self?.commitQuit() }))
    }

    private func archivePeeksForQuit() {
        let before = store.state.archive
        windows.forEach { $0.model.archivePeeks() }
        peeksArchivedForQuit = PeekArchiveCapture(before: before, after: store.state.archive)
    }

    private func takeBackPeeksArchivedForQuit() {
        let open = Set(windows.flatMap { $0.model.peeks.values.map(\.id) })
        let archive = peeksArchivedForQuit.takenBack(from: store.state.archive, stillOpen: open)
        peeksArchivedForQuit = PeekArchiveCapture()
        if archive != store.state.archive { store.edit { $0.archive = archive } }
    }

    private func commitQuit() {
        store.quitting = true
        runtime.beginShutdown()
        store.freeze()
        candidate?.storage.coordinator.freeze()
        downloads.stop()
        engine.saveSessionsForQuit()
    }

    private func confirmsCancellingDownloads() async -> Bool {
        guard !downloads.running.isEmpty else { return true }
        return await quitDownloads.confirms()
    }

    #if DEBUG
        private var rehearsalShell: RehearsalShell {
            RehearsalShell(
                open: { [weak self] in self?.openWindow(style: $0, empty: true) },
                reopen: { [weak self] in self?.openWindow(restoring: $0) },
                openLittle: { [weak self] url in
                    self?.createOrFocusLittleWindow(url.map { .externalLink($0) } ?? .mainMenu, profileID: nil)
                },
                close: { [weak self] id in self?.windows.first { $0.model.id == id }?.window?.close() },
                requestClose: { [weak self] id in
                    self?.windows.first { $0.model.id == id }?.window?.performClose(nil)
                },
                quit: { [weak self] in self?.terminateFromRunLoop() },
                scriptQuit: { [quitDownloads, quitFailure] downloads, failures, delay, before in
                    quitDownloads.scripted = downloads
                    quitFailure.scripted = failures
                    quitFailure.scriptedDelay = delay
                    quitFailure.beforeScripted = before
                },
                quitCoordinator: { [quit] in quit })
        }
    #endif

    private static let autoUpdateRequiredIdleDuration: TimeInterval = 2

    private func inactiveLengthSatisfiedForAutoUpdate(ignoringUserIdle: Bool = false) {
        guard softwareUpdate.canRestartUnattended, autoUpdateCheck == nil else { return }
        autoUpdateCheck = Task {
            defer { autoUpdateCheck = nil }
            let models = windows.map(\.model)
            let idle = CGEventSource.secondsSinceLastEventType(
                .combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
            let reasons = [
                ("active_tabs_blocked_update", models.contains(where: \.hasPagePreventingClosing)),
                (
                    "incognito_windows_with_web_contents_exist",
                    models.contains { $0.sidebarContext == .incognito && !$0.pages.isEmpty }
                ),
                (
                    "window_dialog_sheet_visible",
                    NSApplication.shared.modalWindow != nil
                        || NSApplication.shared.windows.contains { $0.attachedSheet != nil }
                        || models.contains { $0.dialog != nil }
                ),
                ("downloads_in_progress", !downloads.running.isEmpty),
                ("app_active", !ignoringUserIdle && idle < Self.autoUpdateRequiredIdleDuration),
                ("internet_unreachable", !(await Self.isInternetReachable())),
            ].filter(\.1).map(\.0)
            guard reasons.isEmpty, softwareUpdate.canRestartUnattended else {
                return NSLog("Ody: automatic update put off: %@", reasons.joined(separator: ", "))
            }
            RunLoop.main.perform { [softwareUpdate] in
                MainActor.assumeIsolated { softwareUpdate.performUpdate(.automatic) }
            }
        }
    }

    private static func isInternetReachable() async -> Bool {
        let monitor = NWPathMonitor()
        defer { monitor.cancel() }
        for await path in monitor { return path.status == .satisfied }
        return false
    }

    @objc func newWindow(_ sender: Any?) { openWindow() }

    @objc func blankWindow(_ sender: Any?) {
        openWindow(style: .standard(sidebarContext: .standalone), profileID: lastFocusedProfileID)
    }

    @objc func createNewWindow() {
        openWindow()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    @objc func createNewIncognitoWindow() {
        newIncognitoWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    @objc func showAllLittleWindows() {
        for case let little as LittleBrowserWindow in windows.map(\.window) { little.show(on: nil, isNew: false) }
    }

    @objc func closeAllLittleWindows() {
        for window in windows where window.model.isLittle { window.window?.performClose(nil) }
    }

    @objc func newLittleBrowserWindow(_ sender: Any?) { createOrFocusLittleWindow(.mainMenu, profileID: nil) }

    @discardableResult
    private func createOrFocusLittleWindow(
        _ entryPoint: LittleBrowserEntryPoint, profileID: UUID?, claiming created: CreatedBrowser? = nil
    ) -> WindowModel {
        let session = LittleBrowserSession(entryPoint: entryPoint)
        let little = frontLittleWindows
        let standard = frontWindows.first { $0.sidebarContext == .global || $0.sidebarContext == .standalone }
        let opening = LittleOpening(
            entryPoint, claimsEngineWindow: created != nil,
            frontToBack: little.map { LittleOpening.Open(window: WindowID($0.id), shown: $0.littleShownPage) },
            profiles: LittleOpening.Profiles(
                requested: profileID.flatMap { store.state.profile($0)?.id }.map(ProfileID.init),
                ofFrontStandardWindow: (standard?.space?.profileID).map(ProfileID.init),
                firstInEngine: engine.allProfiles().first.map(ProfileID.init),
                fallback: ProfileID(SidebarProfile.defaultID)))
        switch opening {
        case .reuse(let window):
            guard let open = little.first(where: { $0.id == window.rawValue }), let url = entryPoint.url else {
                fatalError("a reused Little window is one of the open ones, for a link")
            }
            open.openLittleLink(url)
            open.little?.session = session
            open.features.little.showTipIfDue()
            open.bringToFront()
            return open
        case .create(let profile, let isPresented):
            let model = openWindow(
                style: .little(
                    LittleBrowserState(
                        session: session, profile: profile.rawValue,
                        shouldShowProfileIndicators: store.state.hasMultipleProfilesInUse,
                        modalState: isPresented ? .presented : .initial)),
                profileID: profile.rawValue, empty: isPresented, claiming: created)
            if let url = entryPoint.url { model.newTab(url) }
            return model
        }
    }

    private func littleDestination(for profileID: UUID) -> UUID? {
        frontWindows.first { $0.sidebarContext == .global && $0.space?.profileID == profileID }?.selectedSpaceID
            ?? store.state.spaces.first { $0.profileID == profileID }?.id
    }

    private var lastFocusedSpaceID: UUID {
        (store.state.spaces.first { $0.id == store.lastFocusedSpaceID } ?? store.state.spaces[0]).id
    }

    private var lastFocusedProfileID: UUID {
        frontWindows.first { $0.sidebarContext != .incognito }?.space?.profileID ?? SidebarProfile.defaultID
    }

    @objc func newIncognitoWindow(_ sender: Any?) {
        guard !incognitoDisabled else {
            return NSLog("Ody: attempted to create an incognito window but incognito is disabled.")
        }
        openWindow(style: .standard(sidebarContext: .incognito), profileID: lastFocusedProfileID)
    }

    private func openLinkInIncognitoWindow(_ url: URL, profileID: UUID) {
        guard !incognitoDisabled else { return }
        let model =
            windows.last { $0.model.sidebarContext == .incognito }?.model
            ?? openWindow(style: .standard(sidebarContext: .incognito), profileID: profileID, empty: true)
        model.bringToFront()
        model.newTab(url)
    }

    private func openURLInNewWindow(_ url: URL, from source: WindowModel) {
        if source.sidebarContext == .incognito {
            openWindow(
                from: source, style: .standard(sidebarContext: .incognito), profileID: source.shownProfileID,
                empty: true
            ).newTab(url)
        } else {
            let global = source.sidebarContext == .global ? source : frontWindows.first { $0.sidebarContext == .global }
            openWindow(from: source, on: global?.selectedSpaceID ?? store.state.spaces[0].id, empty: true).newTab(url)
        }
    }

    @objc func showAbout(_ sender: Any?) {
        let info = Bundle.main.infoDictionary ?? [:]
        var version =
            "\(info["CFBundleShortVersionString"] as? String ?? "") (\(info["CFBundleVersion"] as? String ?? ""))"
        if let chromium = engine.chromiumVersion { version += "\nChromium Engine Version \(chromium)" }
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationVersion: version, .version: "", NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "",
        ])
    }
    @objc func showPreferences(_ sender: Any?) { settings.showWindow(nil) }
    @objc func setAsDefaultBrowser(_ sender: Any?) {
        Task {
            for scheme in ["http", "https"] {
                try? await NSWorkspace.shared.setDefaultApplication(
                    at: Bundle.main.bundleURL, toOpenURLsWithScheme: scheme)
            }
        }
    }
    @objc func checkForUpdates(_ sender: Any?) {
        guard softwareUpdate.isReadyToInstall else { return softwareUpdate.checkForUpdates() }
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.messageText = "\(name) is ready to update!"
        alert.informativeText = "Restart required."
        alert.addButton(withTitle: "Restart")
        alert.addButton(withTitle: "Cancel")
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow else {
            if alert.runModal() == .alertFirstButtonReturn { softwareUpdate.performUpdate(.manual) }
            return
        }
        alert.beginSheetModal(for: window) { [softwareUpdate] response in
            if response == .alertFirstButtonReturn {
                MainActor.assumeIsolated { softwareUpdate.performUpdate(.manual) }
            }
        }
    }
    func showSettingsPane(_ pane: SettingsPane, showAirTrafficControl: Bool = false) {
        settings.showPane(pane, showAirTrafficControl: showAirTrafficControl)
    }
    func openChromiumSettings(_ page: ChromiumSettings, in profileID: UUID) { openSettings(page, in: profileID) }
    @objc func toggleToolbar(_ sender: Any?) { PageToolbar.isShown.toggle() }
    @objc func setAutomaticAppearance(_ sender: Any?) { AppAppearance.set(nil) }
    @objc func setLightAppearance(_ sender: Any?) { AppAppearance.set(.aqua) }
    @objc func setDarkAppearance(_ sender: Any?) { AppAppearance.set(.darkAqua) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        let appearances: [Selector: NSAppearance.Name?] = [
            #selector(setAutomaticAppearance(_:)): nil, #selector(setLightAppearance(_:)): .aqua,
            #selector(setDarkAppearance(_:)): .darkAqua,
        ]
        if let action = item.action, let name = appearances[action] {
            item.state = AppAppearance.current == name ? .on : .off
            return !(NSApplication.shared.keyWindow?.windowController is SettingsWindowController)
        }
        if item.action == #selector(blankWindow(_:)) || item.action == #selector(newIncognitoWindow(_:)) {
            guard !(NSApplication.shared.keyWindow?.windowController is SettingsWindowController) else { return false }
            return item.action == #selector(blankWindow(_:))
                || !incognitoDisabled
        }
        if item.action == #selector(checkForUpdates(_:)) {
            item.title = softwareUpdate.checkForUpdatesMenuTitle
            return softwareUpdate.checkForUpdatesMenuItemEnabled
        }
        if item.action == #selector(showAllLittleWindows) || item.action == #selector(closeAllLittleWindows) {
            return windows.contains { $0.model.isLittle }
        }
        if item.action == #selector(toggleToolbar(_:)) {
            item.title = PageToolbar.isShown ? "Hide Toolbar" : "Show Toolbar"
            let controller = NSApplication.shared.keyWindow?.windowController as? BrowserWindowController
            return (controller?.model.presentedTabIDs.count ?? 0) < 2
        }
        return true
    }

    @objc func quit(_ sender: Any?) {
        if let key = windows.first(where: { $0.window?.isKeyWindow == true }), key.model.little?.isPresented == false {
            key.window?.close()
        }
        guard QuitWarning.isOn else { return terminateFromRunLoop() }
        guard !askingToQuit else { return }
        askingToQuit = true
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.messageText = "Quit \(name)?"
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Quit, and don't ask again")
        let answer: @MainActor (NSApplication.ModalResponse) -> Void = { [weak self] response in
            self?.askingToQuit = false
            guard response != .alertSecondButtonReturn else { return }
            if response == .alertThirdButtonReturn { QuitWarning.isOn = false }
            self?.terminateFromRunLoop()
        }
        if let window = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow {
            alert.beginSheetModal(for: window) { response in MainActor.assumeIsolated { answer(response) } }
        } else {
            answer(alert.runModal())
        }
    }
    private func terminateFromRunLoop() {
        guard !quitScheduled, !quit.isActive else { return }
        quitScheduled = true
        NSApplication.shared.perform(#selector(NSApplication.terminate(_:)), with: nil, afterDelay: 0)
    }

    @objc func importBrowserData(_ sender: Any?) {
        if let importWindow {
            importWindow.makeKeyAndOrderFront(nil)
            return
        }
        let model = frontWindows.first { $0.sidebarContext == .global } ?? openWindow(empty: true)
        guard let window = model.window, window.attachedSheet == nil else { return }
        model.bringToFront()
        importWindow = window
        var relaunches = false
        var succeeded = false
        let ended = { [weak self, weak model] in
            self?.importWindow = nil
            if relaunches { Self.relaunch() }
            if succeeded { model?.present(.importSucceeded, at: .window) }
        }
        DialogSheet.present(on: window, onDismiss: ended) { dismiss in
            BrowserImportView(
                imports: store.features.imports, engine: engine,
                currentSpace: { [weak model] in model?.selectedSpaceID },
                dismiss: dismiss,
                succeed: {
                    succeeded = true
                    dismiss()
                },
                relaunch: {
                    relaunches = true
                    dismiss()
                }
            ) { [weak model] id in
                model?.features.commandBar.close()
                model?.exitLibrary()
                model?.selectSpace(id)
            }
        }
    }

    @objc func restoreData(_ sender: Any?) { restoreData.show() }
    @objc func simulateSoftwareUpdate(_ sender: Any?) { softwareUpdate.simulateUpdateAvailable() }
    @objc func simulateTimeAway(_ sender: Any?) { inactiveLengthSatisfiedForAutoUpdate(ignoringUserIdle: true) }

    private func openHelp(_ url: URL) {
        let model = frontWindows.first { $0.sidebarContext == .global } ?? openWindow()
        model.bringToFront()
        model.newTab(url)
    }

    private func openSettings(_ page: ChromiumSettings, in profileID: UUID) {
        if page != .settings { settings.close() }
        guard let space = store.state.spaces.first(where: { $0.profileID == profileID }) else { return }
        let windows = frontWindows.filter { $0.sidebarContext == .global }
        let model = windows.first { $0.space?.profileID == profileID } ?? windows.first ?? openWindow(on: space.id)
        if model.space?.profileID != profileID { model.selectSpace(space.id) }
        model.bringToFront()
        model.newTab(page.url)
    }

    private func createProfile() {
        guard let model = frontWindows.first else { return }
        model.bringToFront()
        ProfileDialogUtils.createProfile(in: model)
    }

    private func globalWindow(for spaceID: UUID) -> WindowModel {
        let global = frontWindows.filter { $0.sidebarContext == .global }
        return global.first { $0.selectedSpaceID == spaceID } ?? global.first ?? openWindow(on: spaceID, empty: true)
    }

    private var frontWindows: [WindowModel] {
        NSApplication.shared.orderedWindows.compactMap { window in windows.first { $0.window === window }?.model }
    }

    private var frontLittleWindows: [WindowModel] {
        (NSWindow.windowNumbers(options: []) ?? []).compactMap { number in
            windows.first { $0.window?.windowNumber == number.intValue && $0.model.isLittle }?.model
        }
    }

    private static func relaunch() {
        var open = ["open", "-n", Bundle.main.bundlePath]
        if let value = AppEngine.environment("DATA_DIRECTORY") { open += ["--env", "ODY_DATA_DIRECTORY=\(value)"] }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments =
            [
                "-c",
                "while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.1; done; exec \"$@\"",
                "sh",
            ]
            + open
        try? shell.run()
        NSApplication.shared.terminate(nil)
    }

    @discardableResult
    private func openWindow(
        restoring record: WindowRecord? = nil, selecting tabID: UUID? = nil, from source: WindowModel? = nil,
        on spaceID: UUID? = nil, style: WindowStyle = .standard(sidebarContext: .global), profileID: UUID? = nil,
        empty: Bool = false, initialAnimation: WindowInitialAnimation? = nil, claiming created: CreatedBrowser? = nil
    ) -> WindowModel {
        let key = windows.first { $0.window?.isKeyWindow == true } ?? windows.last
        let id = record?.id ?? UUID()
        var style = record?.style ?? style
        var spaceID = spaceID
        if let container = style.container(of: id) {
            if let space = store.state.containers[container] {
                spaceID = space.id
            } else if record == nil {
                var space: SidebarSpace?
                store.edit { space = $0.addContainer(container, profileID: profileID ?? SidebarProfile.defaultID) }
                spaceID = space?.id
            } else {
                style = .standard(sidebarContext: .global)
            }
        }
        let openerSpaceID = (source ?? key?.model).flatMap {
            $0.sidebarContext == .global ? $0.selectedSpaceID : nil
        }
        let controller = BrowserWindowController(
            id: id, style: style, engine: engine, store: store, downloads: downloads,
            downloadEvents: downloadEvents, pictureInPicture: pictureInPicture, softwareUpdate: softwareUpdate,
            spaceID: spaceID ?? openerSpaceID ?? lastFocusedSpaceID, archive: candidate?.archive(for: id),
            restoring: record
        ) { [weak self] closed in
            self?.windows.removeAll { $0 === closed }
            self?.candidate?.detach(closed.model.id)
        }
        candidate?.attach(controller.model, undo: controller.window?.undoManager)
        controller.model.openWindow = { [weak self, weak model = controller.model] tabID in
            self?.openWindow(selecting: tabID, from: model)
        }
        controller.model.globalWindow = { [weak self] spaceID in self?.globalWindow(for: spaceID) }
        controller.model.openLinkInIncognitoWindow = { [weak self] url, profileID in
            self?.openLinkInIncognitoWindow(url, profileID: profileID)
        }
        controller.model.openURLInNewWindow = { [weak self, weak model = controller.model] url in
            if let model { self?.openURLInNewWindow(url, from: model) }
        }
        controller.model.openLittleWindow = { [weak self] entryPoint, profileID in
            self?.createOrFocusLittleWindow(entryPoint, profileID: profileID)
        }
        controller.model.claimedBrowser = created
        controller.model.littleDestination = { [weak self] profileID in self?.littleDestination(for: profileID) }
        let previous = (windows.first { $0.model === source } ?? key)?.window
        let little = controller.model.little
        let littleFrame = little.map { little in
            LittleBrowserFrame.first(
                for: little.session, after: windows.last { $0.model.little?.isPresented == true }?.window)
        }
        windows.append(controller)
        controller.open(cascadingFrom: previous, littleFrame: littleFrame, initialAnimation: initialAnimation)
        controller.model.features.little.updateDestination()
        if record == nil {
            if let opener = source ?? key?.model { controller.model.inheritCollapsedPinnedSpaces(from: opener) }
            if let tabID {
                controller.model.select(tabID)
            } else if !empty {
                controller.model.features.commandBar.open(.newTab)
            }
        }
        return controller.model
    }
}

@MainActor
enum MissingProfileAlert {
    static func show(for spaceNames: [String]) {
        let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Ody"
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Missing Profile!"
        alert.informativeText = """
            Looks like one or more of your Profiles is missing from this computer. \(name) has reverted to using \
            your Default profile for space(s):

            \(spaceNames.joined(separator: ", "))
            """
        alert.runModal()
    }
}
