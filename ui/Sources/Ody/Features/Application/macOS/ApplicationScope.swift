import AppKit
import ODK
import OdyAdBlocker
import OdyAnalytics
import OdyApplication
import OdyDomain
import OdyIdentity
import OdyLinkRouting
import OdyProfiles

@MainActor
final class ApplicationScope {
    let engine: any BrowserApplication
    let runtime: PageRuntime
    let optimizer: EngineOptimizer
    let storage: BrowserStorage
    let windows = OpenWindows()
    let features: ApplicationFeatures
    let liveFolders: StoreLiveFolders
    let favicons: SavedFavicons
    let locks = PageLocks(registrableDomain: RegistrableDomain.of)
    let pageHosts = PageHosts()
    let commandBarPicks: CommandBarPicks
    let commandBarProfileStates = CommandBarProfileStates()
    let topBarColors = TopBarColorClient()
    let snapshots = ContentSnapshotClient()
    let home: StorableHome
    let keyBindings: KeyBindingsClient
    let adBlocker: AdBlocker
    let analytics: AnalyticsClient
    let developerMode: DeveloperModeClient
    let linkRouting: LinkRoutingClient
    let downloads: DownloadsController
    let downloadEvents: EngineDownloadEvents
    let spaceRemoval = SpaceRemovals()
    var isQuitting = false
    var lastSpace: SpaceID?
    var didCreateProfile: (ProfileID) -> Void = { _ in }
    var showShortcut: (String) -> Void = { _ in }
    var showSettings: (SettingsPane, Bool) -> Void = { _, _ in }
    var openChromiumSettings: (ChromiumSettings, ProfileID) -> Void = { _, _ in }
    private let profilesHost: StoreProfilesHost
    private let importHost: StoreImportHost
    private let mediaHost: StoreMediaHost
    private var pendingCapture: Task<Void, Never>?
    private var reconciling = false
    private var reconcileAgain = false

    init(
        directory: URL, engine: any BrowserApplication, recovery: ImportRecoveryFiles, runtime: PageRuntime,
        storage: BrowserStorage
    ) {
        self.engine = engine
        self.runtime = runtime
        optimizer = EngineOptimizer(
            runtime: runtime, sites: KeptSites(directory: directory, registrableDomain: RegistrableDomain.of))
        self.storage = storage
        let initial = BrowserProfile.initialID
        features = ApplicationFeatures(
            imports: ImportController(
                profiles: ImportProfiles(
                    file: directory.appendingPathComponent(recovery.profiles), engine: engine, defaultProfile: initial),
                history: ImportHistory(file: directory.appendingPathComponent(recovery.history)), engine: engine,
                defaultProfile: initial), liveFolders: LiveFolderRefreshes(engine: engine),
            accounts: AccountPreviews(directory: directory), captures: CaptureLibrary(directory: directory))
        liveFolders = StoreLiveFolders(stores: storage.stores, refreshes: features.liveFolders)
        favicons = SavedFavicons(directory: directory)
        commandBarPicks = CommandBarPicks(directory: directory)
        home = StorableHome(directory: directory)
        keyBindings = KeyBindingsClient(directory: directory)
        developerMode = DeveloperModeClient(directory: directory)
        adBlocker = AdBlocker(directory: directory, engine: EngineBlockLists(engine: engine))
        analytics = .live(directory: directory)
        linkRouting = LinkRoutingClient(directory: directory)
        downloadEvents = EngineDownloadEvents(engine: engine)
        let stores = storage.stores
        downloads = DownloadsController(
            dependencies: .engine(engine, events: downloadEvents) {
                stores.regularStores.map(\.context.profile.rawValue)
            })
        lastSpace = storage.application.records.lastSpace
        profilesHost = StoreProfilesHost()
        importHost = StoreImportHost()
        mediaHost = StoreMediaHost(windows: windows)
        commandBarPicks.prune(keeping: regularProfiles.map(\.rawValue))
        features.imports.recover(
            adopted: storage.coordinator.isFrozen ? nil : Set(regularProfiles.map(\.rawValue)),
            spaces: Set(stores.directory.references.map(\.space.rawValue)))
        connect()
    }

    var stores: ContextStores { storage.stores }

    var regularProfiles: [ProfileID] { stores.regularStores.map(\.context.profile) }

    var profiles: [ProfileEntry] {
        engine.allProfiles().compactMap { id in
            let profile = ProfileID(id)
            if features.imports.profiles.pending.contains(id), !regularProfiles.contains(profile) { return nil }
            return ProfileEntry(id: profile, name: engine.userVisibleName(of: id) ?? "")
        }
    }

    func name(of profile: ProfileID) -> String { engine.userVisibleName(of: profile.rawValue) ?? "" }

    var router: LinkRouter {
        LinkRouter(routing: linkRouting.state, littleTakesExternalLinks: LittleBrowserPreferences.opensExternalLinks)
    }

    func routedSpace(for url: URL?, recent: SpaceID) -> SpaceID {
        SpaceID(router.space(for: url, recent: recent.rawValue) { isShared(SpaceID($0)) })
    }

    func routedSpace(for url: URL?, from space: SpaceID) -> SpaceID? {
        router.otherSpace(for: url, from: space.rawValue) { isShared(SpaceID($0)) }.map { SpaceID($0) }
    }

    func isShared(_ space: SpaceID) -> Bool { stores.directory.context(of: space) != nil }

    func firstSpace(of profile: ProfileID) -> SpaceID? {
        stores.directory.references.first { $0.context.profile == profile && !$0.context.isPrivate }?.space
    }

    func scheduleCapture() {
        guard !storage.coordinator.isFrozen, pendingCapture == nil else { return }
        pendingCapture = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard let self, !Task.isCancelled else { return }
            pendingCapture = nil
            capture()
        }
    }

    @discardableResult
    func capture() -> Bool {
        features.imports.history.flush()
        let captured = storage.capture()
        var kept: Set<ContentID> = []
        for store in stores.stores.values {
            kept.formUnion(store.records.tabByContent.keys)
            kept.formUnion(store.records.archive.map { ContentID($0.id.rawValue) })
        }
        favicons.prune(keeping: kept)
        return captured
    }

    func flushForQuit() -> Bool {
        pendingCapture?.cancel()
        pendingCapture = nil
        features.imports.history.flush()
        return storage.captureAndFlush()
    }

    func freeze() {
        pendingCapture?.cancel()
        storage.coordinator.freeze()
    }

    private func connect() {
        profilesHost.app = self
        profilesHost.front = { [windows] in windows.all.first { $0.window?.isMainWindow == true }?.profile }
        importHost.app = self
        features.profiles.host = profilesHost
        features.imports.host = importHost
        features.imports.committed = { [analytics] in analytics.feature(.browserImport) }
        features.liveFolders.host = liveFolders
        features.media.host = mediaHost
        storage.captureWindows = { [windows] closed in
            for window in windows.all {
                closed.capture(
                    window.id, kind: window.kind, membership: window.selection.membership, local: window.state.local)
            }
        }
        storage.lastSpace = { [weak self] in self?.lastSpace }
        stores.changed = { [weak self] _ in self?.storesChanged() }
        liveFolders.quitting = { [weak self] in self?.isQuitting ?? true }
        liveFolders.kept = { [windows] in Set(windows.all.compactMap(\.selection.current)) }
        liveFolders.shownSpaces = { [windows] in Set(windows.all.map(\.selection.shownSpace)) }
        liveFolders.lookUpIcon = { [engine, favicons] content, pages, profile in
            Task { @MainActor in
                let context = engine.browserContext(id: profile.rawValue)
                for page in pages {
                    guard let icon = await context.favicon(forPageAt: page) else { continue }
                    return favicons.set(icon, for: content)
                }
            }
        }
        liveFolders.prune()
        runtime.windowClosed = { [weak self] record in
            guard let self, !runtime.isShuttingDown, !storage.coordinator.isFrozen else { return }
            storage.closedWindows.record(record)
        }
    }

    func recognizeWindows() {
        for window in windows.regular {
            for store in stores.regularStores where !store.records.windows.contains(window.id) {
                _ = try? store.commit(.recognizeWindow(window.id))
            }
        }
    }

    private func storesChanged() {
        guard !reconciling else { return reconcileAgain = true }
        reconciling = true
        defer { reconciling = false }
        repeat {
            reconcileAgain = false
            let stores = stores
            features.accounts.tabsChanged { content in
                stores.stores.values.first { !$0.context.isPrivate && $0.owner(of: ContentID(content)) != nil }?
                    .context.profile.rawValue
            }
            liveFolders.prune()
            runtime.keepReopenHandles { stores.store($0.context)?.owner(of: $0.content) != nil }
            optimizer.sites.endPrivateSessions { stores.store($0) == nil }
            recognizeWindows()
            for window in windows.all { window.reconcile() }
        } while reconcileAgain
        scheduleCapture()
    }
}
