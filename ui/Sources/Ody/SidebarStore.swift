import AppKit
import Foundation
import ODK
import Observation
import OdyApplication
import OdyDomain

@MainActor
@Observable
final class SidebarStore {
    private(set) var state: SidebarState
    private var removedFavicons = 0
    @ObservationIgnored private(set) var windows: [WindowModel] = []
    var peekOnShiftClick = !UserDefaults.standard.bool(forKey: "disableShiftClickToOpenLinksInModal") {
        didSet { UserDefaults.standard.set(!peekOnShiftClick, forKey: "disableShiftClickToOpenLinksInModal") }
    }
    var peekFromPinnedTabs = UserDefaults.standard.object(forKey: "modalEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(peekFromPinnedTabs, forKey: "modalEnabled") }
    }
    @ObservationIgnored let liveFolderRefreshes = LiveFolderRefreshes()
    @ObservationIgnored let savedWindows: [WindowRecord]
    @ObservationIgnored var sidebarViewPreferences: SidebarViewPreferences {
        didSet { scheduleSave() }
    }
    @ObservationIgnored var lastFocusedSpaceID: UUID? {
        didSet { if lastFocusedSpaceID != oldValue { scheduleSave() } }
    }
    @ObservationIgnored let runtime: PageRuntime
    @ObservationIgnored let features = ApplicationFeatures()
    @ObservationIgnored let pageHosts = PageHosts()
    @ObservationIgnored private let persistence: SidebarPersistence
    @ObservationIgnored private let favicons: FaviconCache
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var sweep: Task<Void, Never>?
    @ObservationIgnored private var littleSweep: Task<Void, Never>?
    @ObservationIgnored private var frozen = false
    @ObservationIgnored let importProfiles: ImportProfiles
    @ObservationIgnored let importHistory: ImportHistory
    @ObservationIgnored var quitting = false
    @ObservationIgnored var closing: [UUID: CloseRequest] = [:]
    @ObservationIgnored var urlLocks: [UUID: (url: URL?, state: URLLockState)] = [:]
    @ObservationIgnored var archivingPins: Set<UUID> = []
    @ObservationIgnored var deletingSpaces: [UUID: ClosingSpace] = [:]
    @ObservationIgnored let commandBarPicks: CommandBarPicks
    @ObservationIgnored let commandBarProfileStates = CommandBarProfileStates()
    @ObservationIgnored let topBarColors = TopBarColorClient()
    @ObservationIgnored let contentSnapshots = ContentSnapshotClient()
    @ObservationIgnored let captureLibrary: CaptureLibrary
    @ObservationIgnored let home: StorableHome
    @ObservationIgnored let keyBindings: KeyBindingsClient
    @ObservationIgnored private var gmailInboxes: [UUID: [GmailAccount: GmailInbox]] = [:]

    @ObservationIgnored private var outlookInboxes: [UUID: [OutlookMailbox: OutlookInbox]] = [:]
    @ObservationIgnored private var outlookCalendars: [UUID: [OutlookMailbox: OutlookCalendar]] = [:]
    @ObservationIgnored var outlookSignIns: [UUID: (target: any OutlookSignInTarget, request: OutlookAuthorization)] =
        [:]
    private let outlookCredentials: OutlookCredentials

    func outlookInbox(for mailbox: OutlookMailbox, profile: UUID) -> OutlookInbox {
        if let inbox = outlookInboxes[profile]?[mailbox] { return inbox }
        let inbox = OutlookInbox(mailbox: mailbox, profile: profile, credentials: outlookCredentials)
        outlookInboxes[profile, default: [:]][mailbox] = inbox
        return inbox
    }

    func outlookCalendar(for mailbox: OutlookMailbox, profile: UUID) -> OutlookCalendar {
        if let schedule = outlookCalendars[profile]?[mailbox] { return schedule }
        let schedule = OutlookCalendar(mailbox: mailbox, profile: profile, credentials: outlookCredentials)
        outlookCalendars[profile, default: [:]][mailbox] = schedule
        return schedule
    }

    private let calendarDirectory: URL
    @ObservationIgnored private var calendars: [UUID: GoogleCalendarSchedule] = [:]

    func calendar(for profile: UUID) -> GoogleCalendarSchedule {
        if let existing = calendars[profile] { return existing }
        let schedule = GoogleCalendarSchedule(directory: calendarDirectory, profile: profile)
        calendars[profile] = schedule
        return schedule
    }

    func gmailInbox(for account: GmailAccount, profile: UUID) -> GmailInbox {
        if let inbox = gmailInboxes[profile]?[account] { return inbox }
        let inbox = GmailInbox(account: account)
        gmailInboxes[profile, default: [:]][account] = inbox
        return inbox
    }

    @ObservationIgnored let previewPreferences = PreviewPreferences()
    @ObservationIgnored let adBlocker: AdBlocker
    @ObservationIgnored let developerMode: DeveloperModeClient
    @ObservationIgnored let linkRouting: LinkRoutingClient
    @ObservationIgnored let sessionRestoration: SessionRestorationClient
    @ObservationIgnored var didCreateProfile: (UUID) -> Void = { _ in }
    @ObservationIgnored var restoreMatcher: (any RestoreMatching)?
    @ObservationIgnored var storageCapture: () -> Void = {}
    @ObservationIgnored var blocksProfileDeletion: (UUID) -> Bool = { _ in false }
    @ObservationIgnored var showShortcut: (String) -> Void = { _ in }

    init(directory: URL, engine: any BrowserApplication, recovery: ImportRecoveryFiles, runtime: PageRuntime) {
        self.runtime = runtime
        outlookCredentials = OutlookCredentials(directory: directory)
        calendarDirectory = directory
        persistence = SidebarPersistence(directory: directory)
        importProfiles = ImportProfiles(
            file: directory.appendingPathComponent(recovery.profiles),
            otherFile: directory.appendingPathComponent(recovery.otherEngineProfiles), engine: engine)
        importHistory = ImportHistory(file: directory.appendingPathComponent(recovery.history))
        favicons = FaviconCache(directory: directory)
        commandBarPicks = CommandBarPicks(directory: directory)
        captureLibrary = CaptureLibrary(directory: directory)
        home = StorableHome(directory: directory)
        keyBindings = KeyBindingsClient(directory: directory)
        developerMode = DeveloperModeClient(directory: directory)
        adBlocker = AdBlocker(directory: directory, engine: engine)
        linkRouting = LinkRoutingClient(directory: directory)
        sessionRestoration = SessionRestorationClient(directory: directory)
        state = persistence.loadSidebar() ?? .initial()
        let windows = persistence.loadWindows()
        savedWindows = windows?.windows ?? []
        sidebarViewPreferences = windows?.sidebarViewPreferences ?? SidebarViewPreferences()
        lastFocusedSpaceID = windows?.lastFocusedSpaceID
        commandBarPicks.prune(keeping: state.profiles.map(\.id))
        importProfiles.recover(keeping: persistence.canSaveSidebar ? state : nil)
        importHistory.recover(keeping: persistence.canSaveSidebar ? state : nil)
    }

    func edit(_ change: (inout SidebarState) -> Void) {
        let profiles = state.profiles.map(\.id)
        change(&state)
        outlookSignIns = outlookSignIns.filter { state.profile(containing: $0.key)?.id == $0.value.target.profile }
        state.dissolveSplitViews()
        state.resetMovedLiveFolders()
        liveFolderRefreshes.cancelRemovedFolders(in: state)
        if state.profiles.map(\.id) != profiles { commandBarPicks.prune(keeping: state.profiles.map(\.id)) }
        for window in windows { window.reconcile() }
        scheduleSave()
    }

    func resetMissingProfiles(in engine: any BrowserApplication) -> [String] {
        guard engine.listsEveryProfile else { return [] }
        let known = Set(
            engine.allProfiles() + state.profiles.filter { $0.pendingName != nil }.map(\.id)
                + [SidebarProfile.defaultID])
        let missing = state.allSpaces.filter { !known.contains($0.profileID) }
        guard !missing.isEmpty else { return [] }
        edit { $0.setProfile(SidebarProfile.defaultID, forSpaces: missing.map(\.id)) }
        return missing.filter { state.isGlobal($0.id) }.map(\.name)
    }

    func handProfileNames(to engine: any BrowserApplication) {
        guard state.profiles.contains(where: { $0.pendingName != nil }) else { return }
        edit { state in
            for index in state.profiles.indices {
                guard let name = state.profiles[index].pendingName else { continue }
                engine.browserContext(id: state.profiles[index].id).setUserVisibleName(name)
                state.profiles[index].pendingName = nil
            }
        }
    }

    func deleteProfile(_ id: UUID, from engine: any BrowserApplication) -> Bool {
        guard id != SidebarProfile.defaultID, !state.allSpaces.contains(where: { $0.profileID == id }),
            !importHistory.running.contains(id), !blocksProfileDeletion(id)
        else {
            return false
        }
        for window in windows { window.forgetProfile(id) }
        guard engine.deleteBrowserContext(id: id) else { return false }
        outlookInboxes.removeValue(forKey: id)?.values.forEach { $0.cancel() }
        outlookCalendars.removeValue(forKey: id)?.values.forEach { $0.cancel() }
        outlookCredentials.removeProfile(id)
        calendars.removeValue(forKey: id)?.forget()
        do { try GoogleCalendarCredentials(directory: calendarDirectory, profile: id).remove() } catch {
            NSLog("Ody could not remove the deleted profile’s Google Calendar credentials.")
        }
        gmailInboxes[id] = nil
        edit { $0.removeProfile(id) }
        return true
    }

    func routesToLittleWindow(_ url: URL) -> Bool {
        let rule = linkRouting.state.rule(for: url)
        if rule == nil, LittleBrowserPreferences.opensExternalLinks { return true }
        if case .littleArc = rule?.destination ?? linkRouting.state.defaultDestination { return true }
        return false
    }

    func routedSpace(for url: URL?, recent: UUID) -> UUID {
        let destination = linkRouting.state.rule(for: url)?.destination ?? linkRouting.state.defaultDestination
        guard case .space(let id) = destination.target, state.space(id) != nil else { return recent }
        return id
    }

    func routedSpace(for url: URL?, from spaceID: UUID) -> UUID? {
        guard case .space(let id)? = linkRouting.state.rule(for: url)?.destination.target, id != spaceID,
            state.space(id) != nil
        else { return nil }
        return id
    }

    func routesInAppLinkToLittleWindow(_ url: URL?) -> Bool {
        if case .littleArc = linkRouting.state.rule(for: url)?.destination { true } else { false }
    }

    func setSavedPage(_ tabID: UUID, title: String?, url: URL?) {
        state.setSavedPage(tabID, title: title, url: url)
    }

    func savedFavicon(_ id: UUID) -> NSImage? {
        _ = removedFavicons
        return favicons.image(for: id)
    }

    func setSavedFavicon(_ tabID: UUID, _ favicon: NSImage?) {
        if let favicon {
            favicons.set(favicon, for: tabID)
        } else if favicons.remove(for: tabID) {
            removedFavicons += 1
        }
    }

    func markViewed(_ tabID: UUID) {
        state.markViewed(tabID)
    }

    func archivePage(_ page: any Page, in spaceID: UUID?) {
        state.archivePage(id: page.id, title: page.title, url: page.url, in: spaceID)
    }

    func startAutoArchive() {
        sweep = Task { [weak self] in
            while let self, !Task.isCancelled {
                autoArchive()
                try? await Task.sleep(for: .seconds(15 * 60))
            }
        }
    }

    func startLittleAutoArchive() {
        littleSweep = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            while let self, !Task.isCancelled {
                archiveIdleLittlePages()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    private func archiveIdleLittlePages() {
        let before = Date.now.addingTimeInterval(-LittleBrowserPreferences.autoArchiveThreshold.seconds)
        for window in windows where window.isLittleIdle(since: before) { window.archiveLittlePages() }
        let open = Set(windows.map(\.id))
        for (container, space) in state.containers {
            guard case .littleBrowser(let windowID) = container, !open.contains(windowID) else { continue }
            let tabIDs = state.tabs(in: space.id).map(\.id)
            let dates = savedWindows.first { $0.id == windowID }?.lastActiveDates ?? [:]
            guard !tabIDs.isEmpty, tabIDs.allSatisfy({ dates[$0].map { $0 < before } ?? false }) else { continue }
            edit { state in tabIDs.forEach { state.archiveTab($0, reason: .auto) } }
        }
    }

    private func autoArchive() {
        let due = state.tabsDueForArchive(shown: Set(windows.flatMap(\.presentedTabIDs))) {
            AutoArchiveThresholds.threshold(for: $0).seconds
        }
        guard !due.isEmpty else { return }
        for tabID in due {
            if let key = runtime.index.key(of: ContentID(tabID)), runtime.index.contents[key]?.page != nil,
                let holder = windows.first(where: { $0.windowID == runtime.holder(of: key) })
            {
                holder.close(tabID, reason: .auto)
            } else {
                state.archiveTab(tabID, reason: .auto)
            }
        }
        state.dissolveSplitViews()
        for window in windows { window.reconcile() }
        scheduleSave()
    }

    func addWindow(_ window: WindowModel) {
        windows.append(window)
        runtime.register(window.windowID, kind: window.style.kind, host: window)
        scheduleSave()
    }

    func removeWindow(_ window: WindowModel) {
        windows.removeAll { $0 === window }
        guard !quitting else { return }
        let open = Set(windows.compactMap { $0.style.container(of: $0.id) })
        let littleTabIDs = window.isLittle ? state.tabs(in: window.selectedSpaceID).map(\.id) : []
        edit { state in
            for tabID in littleTabIDs { state.archiveTab(tabID, reason: .manual) }
            for container in state.containers.keys where !open.contains(container) { state.removeContainer(container) }
        }
        scheduleSave()
    }

    func windowStateChanged() {
        scheduleSave()
    }

    var backups: [SidebarBackup] { persistence.backups() }

    var hasSavedSidebar: Bool { persistence.hasSidebar }
    var canImport: Bool { !quitting && !frozen && persistence.canSaveSidebar }

    func visibleProfiles(in engine: any BrowserApplication) -> [ProfileState] {
        engine.allProfiles().compactMap { id in
            if importProfiles.pending.contains(id), state.profile(id) == nil { return nil }
            return ProfileState(id: id, name: engine.userVisibleName(of: id) ?? "")
        }
    }

    func importDestinations(in engine: any BrowserApplication) -> [ProfileState] {
        var profiles = visibleProfiles(in: engine)
        let listed = Set(profiles.map(\.id))
        for (index, profile) in state.profiles.enumerated() where !listed.contains(profile.id) {
            let isDefault = profile.id == SidebarProfile.defaultID
            guard isDefault || !engine.listsEveryProfile else { continue }
            let name = engine.userVisibleName(of: profile.id) ?? (isDefault ? "Personal" : "Profile \(index + 1)")
            profiles.append(ProfileState(id: profile.id, name: name))
        }
        return profiles
    }

    func commitImport(_ candidate: SidebarState, history: [ImportHistory.Job], firstSpace: UUID) throws {
        guard canImport else { throw ImportError.save }
        do {
            try importHistory.commit(history, firstSpace: firstSpace) {
                try persistence.commitImport(candidate, replacing: state)
            }
        } catch {
            throw ImportError.save
        }
        edit { $0 = candidate }
        do {
            try importProfiles.clear()
        } catch {
            NSLog("Ody could not clear the completed profile import: %@", "\(error)")
        }
    }

    func read(_ backup: SidebarBackup) throws -> SidebarState { try persistence.read(backup) }

    func restore(_ backup: SidebarBackup) throws {
        try importProfiles.prepareForRestore(replacing: persistence.canSaveSidebar ? state : nil)
        try persistence.restore(backup)
        pendingSave?.cancel()
        frozen = true
    }

    func flush() -> Bool {
        let linked = sessionRestoration.save(sessionRestorationMapping)
        guard !frozen else { return linked }
        pendingSave?.cancel()
        return save() && linked
    }

    func freeze() {
        pendingSave?.cancel()
        frozen = true
        sessionRestoration.freeze()
    }

    private func scheduleSave() {
        guard !frozen else { return }
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }

    private var sessionRestorationMapping: [SessionRestorationClient.Key: Int32] {
        var mapping: [SessionRestorationClient.Key: Int32] = [:]
        for window in windows where window.sidebarContext != nil && window.sidebarContext != .incognito {
            for (tabID, page) in window.pages where page.tabSessionID >= 0 {
                guard let profile = state.profile(containing: tabID) else { continue }
                mapping[.init(itemId: tabID, browser: .init(windowID: window.id, contextID: profile.id))] =
                    page.tabSessionID
            }
        }
        return mapping
    }

    @discardableResult
    private func save() -> Bool {
        importHistory.flush()
        let saved = persistence.save(
            state,
            windows: WindowsSnapshot(
                sidebarViewPreferences: sidebarViewPreferences,
                windows: windows.filter { $0.sidebarContext != .incognito }.map(\.record),
                lastFocusedSpaceID: lastFocusedSpaceID))
        let linked = sessionRestoration.save(sessionRestorationMapping)
        storageCapture()
        favicons.prune(keeping: Set(state.tree.items.values.compactMap { $0.tab?.id } + state.archive.map(\.id)))
        return saved && linked
    }
}

enum CloseRequest: Equatable {
    case window(UUID, group: ClosedGroup? = nil)
    case auto

    var windowID: UUID? {
        if case .window(let id, _) = self { id } else { nil }
    }

    var group: ClosedGroup? {
        if case .window(_, let group) = self { group } else { nil }
    }
}

struct ClosingSpace {
    let id: UUID
    let window: WindowModel
    var closing: Set<UUID>
    var kept = false
}
