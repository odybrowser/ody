import AppKit
import Carbon.HIToolbox
import Foundation
import ODK
import Observation
import OdyApplication
import OdyDomain

@MainActor
@Observable
final class WindowModel: WindowHost {
    typealias Engine = ODKEngine

    let id: UUID
    private(set) var style: WindowStyle {
        didSet { store.windowStateChanged() }
    }
    var sidebarContext: SidebarContext? { style.sidebarContext }
    var isLittle: Bool { little != nil }
    var little: LittleBrowserState? {
        get {
            if case .little(let state) = style { state } else { nil }
        }
        set {
            if let newValue, isLittle { style = .little(newValue) }
        }
    }
    private(set) var selectedSpaceID: UUID {
        didSet {
            refreshLiveFolders()
            dismissSpaceStyleEditor()
            updateCommandBarForSelection()
            loadExtensions()
            presentationChanged(.space)
            dropLeftNavigations()
            dismissModalItemSwitcher()
            noteFocusedSpace()
        }
    }
    private(set) var selectedTabIDs: [UUID: UUID] = [:] {
        didSet {
            selectionCount += 1
            if little?.isPresented == false, selectedTabID != nil { little?.modalState = .presented }
            for tabID in selectedTabIDs.values { presentation.remember(ContentID(tabID)) }
            updateCommandBarForSelection()
            presentationChanged()
            dropLeftNavigations()
        }
    }
    private(set) var pages: [UUID: any Page] = [:] {
        didSet { presentationChanged(.runtime) }
    }
    private var settledLiveTitles: [UUID: String] = [:]
    private(set) var placeholders: [UUID: NSImage] = [:]
    private(set) var peeks: [UUID: any Page] = [:] {
        didSet { peekTransition.keep(Set(peeks.values.map(\.id))) }
    }
    let peekTransition = PeekTransition()
    @ObservationIgnored private var peekAwaitingDismissal: (pageID: UUID, wait: Task<Void, Never>)?
    @ObservationIgnored private var pagesConsumingEscape: Set<UUID> = []
    private(set) var spaceCreation: SpaceCreationState? {
        didSet {
            updateCommandBarForSelection()
            presentationChanged()
        }
    }
    private(set) var spaceStyleEditor: WindowSpaceStyleEditorPresentation?
    var spaceStyleEditorPresetPage = 0
    private(set) var collapsedPinnedSpaces: Set<UUID> = []
    private(set) var expandedFolderIDs: Set<UUID> = []
    var editingFolderID: UUID?
    var renamingItemID: UUID?
    private(set) var sidebarReveals = 0
    private(set) var liveFolderReveal: (id: UUID, start: Date)?
    private var departingPeekTargets: [UUID: Set<UUID>] = [:]
    @ObservationIgnored private var departingPeekTasks: [UUID: Task<Void, Never>] = [:]
    private(set) var multiSelection = SidebarMultiSelection()
    private(set) var library: LibrarySection? {
        didSet {
            if let library { store.home.lastSelectedHomePage = library }
            if library != .archive { closeArchivePeek() }
            libraryModel.sectionChanged(to: library)
        }
    }
    var captureLibrary: CaptureLibrary { store.captureLibrary }
    var home: StorableHome { store.home }
    var lastLibrarySection: LibrarySection {
        librarySections.contains(store.home.lastSelectedHomePage) ? store.home.lastSelectedHomePage : librarySections[0]
    }
    var librarySections: [LibrarySection] {
        sidebarContext == .incognito ? [.media, .downloads] : LibrarySection.allCases
    }
    private(set) var sidebarMode: SidebarMode
    private(set) var sidebarWidth: CGFloat
    private(set) var dialogs: [UUID: [PageDialog]] = [:]
    private(set) var permissionRequests: [UUID: [PagePermissionRequest]] = [:]
    private var answeredPermissionRequest: (pageID: UUID, request: PagePermissionRequest)?
    private(set) var extensionRequests: [UUID: [PageExtensionRequest]] = [:]
    private var openSaveDeclines: [ObjectIdentifier: () -> Void] = [:]
    private(set) var webDialog: WebDialog?
    private(set) var browsers: [UUID: any Browser] = [:]
    var littleMoveButtonFrame = CGRect.zero
    @ObservationIgnored var afterClose: (() -> Void)?
    private(set) var commandBar: CommandBar?
    private(set) var lastActiveDates: [UUID: Date] = [:]
    private(set) var createdDates: [UUID: Date] = [:]
    private(set) var modalItemSwitcher: ModalItemSwitcher?
    let regionCapture = RegionCapture()
    let portraitCapture = PortraitCaptureController()
    private(set) var toast: WindowToast?
    var findInPage: [UUID: FindInPage.State] = [:]
    @ObservationIgnored var findInPageQuery: String?
    @ObservationIgnored private weak var queuedHotkey: NSMenuItem?
    @ObservationIgnored private var toastRemoval: Task<Void, Never>?
    @ObservationIgnored var hoversToast = false
    @ObservationIgnored private var commandBarSelection: (spaceID: UUID, tabID: UUID?)?
    @ObservationIgnored var bringToFront: () -> Void = {}
    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored private var awaitedRestoration: (profileID: UUID, tabID: UUID?)?
    @ObservationIgnored var openWindow: (_ tabID: UUID) -> Void = { _ in }
    @ObservationIgnored var globalWindow: (_ spaceID: UUID) -> WindowModel? = { _ in nil }
    @ObservationIgnored var openLinkInIncognitoWindow: (_ url: URL, _ profileID: UUID) -> Void = { _, _ in }
    @ObservationIgnored var openURLInNewWindow: (_ url: URL) -> Void = { _ in }
    @ObservationIgnored var openLittleWindow: (_ entryPoint: LittleBrowserEntryPoint, _ profileID: UUID?) -> Void = {
        _, _ in
    }
    @ObservationIgnored var claimedBrowser: CreatedBrowser?
    @ObservationIgnored var littleDestination: (_ profileID: UUID) -> UUID? = { _ in nil }
    @ObservationIgnored let downloads: DownloadsController
    @ObservationIgnored private let downloadEvents: EngineDownloadEvents
    @ObservationIgnored let libraryModel: LibraryViewModel
    @ObservationIgnored let presentation: WindowPresentation
    @ObservationIgnored let focus = FocusRouter()
    @ObservationIgnored let sidebar: WindowSidebar
    @ObservationIgnored private(set) lazy var rowChrome = LegacyRowChrome(model: self)
    @ObservationIgnored private(set) lazy var sidebarDrag = SidebarDrag(
        sidebar: sidebar, presentation: presentation
    ) { [weak self] in
        guard let self else { return SidebarDrag.Conditions(allowsPageDrop: false, allowsPaging: false) }
        let open = library == nil
        return SidebarDrag.Conditions(
            allowsPageDrop: open && !coversWindow,
            allowsPaging: open && sidebarContext == .global && spaceCreation == nil)
    }
    @ObservationIgnored private let sidebarQueries = LegacySidebarQueries()
    @ObservationIgnored private let sidebarCommands = LegacySidebarCommands()
    @ObservationIgnored var showsSidebarPreview: () -> Bool = { false }
    @ObservationIgnored let softwareUpdate: SoftwareUpdate
    @ObservationIgnored let pictureInPicture: PictureInPicture
    @ObservationIgnored private var shownPages: [any Page] = []
    @ObservationIgnored let engine: any BrowserApplication
    @ObservationIgnored private var calendarSignIns: [UUID: (schedule: GoogleCalendarSchedule, previous: UUID?)] = [:]
    @ObservationIgnored private let store: SidebarStore
    @ObservationIgnored private var previousTabID: UUID? {
        didSet {
            guard previousTabID != oldValue else { return }
            previousExpiry?.cancel()
            guard previousTabID != nil else { return }
            previousExpiry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(300))
                if !Task.isCancelled { self?.previousTabID = nil }
            }
        }
    }
    @ObservationIgnored private var previousExpiry: Task<Void, Never>?
    @ObservationIgnored private var deselectedTabIDs: Set<UUID> = []
    @ObservationIgnored private var reopenableTabID: UUID?
    @ObservationIgnored private var openerPool: Set<UUID> = []
    @ObservationIgnored private var referrerSelections: [UUID: UUID] = [:]
    @ObservationIgnored private var selectionCount = 0
    var proposedSplitViewDropTarget: SplitViewDropTarget? {
        get { presentation.proposal.map(SplitViewDropTarget.init) }
        set { presentation.proposal = newValue?.proposal }
    }
    var emptySplitViewPaneIndex: Int? { presentation.pending?.index }
    @ObservationIgnored private(set) lazy var paneSurfaces = LegacyPaneSurfaces(model: self)
    @ObservationIgnored private(set) var queuedNavigations: [UUID: QueuedNavigation] = [:]
    @ObservationIgnored private var autocompletes: [UUID: any Autocomplete] = [:]
    @ObservationIgnored private var littleDownloads: EngineDownloadListener?
    @ObservationIgnored private var closedGroups: [ClosedGroup] = []
    @ObservationIgnored var undoManager: ArcUndoManager?
    private var archivePeekID: UUID?

    var state: SidebarState { store.state }
    var developerMode: DeveloperModeClient { store.developerMode }

    var developerModeURL: URL? {
        guard !isLittle, peek == nil, placeholder == nil, let url = page?.url, let host = url.host(), !host.isEmpty
        else {
            return nil
        }
        return url
    }
    var spaces: [SidebarSpace] {
        guard let container = style.container(of: id) else { return state.spaces }
        return state.containers[container].map { [$0] } ?? []
    }
    var previewPreferences: PreviewPreferences { store.previewPreferences }

    func calendarPreview(for tabID: UUID) -> (site: CalendarPreviewSite, schedule: GoogleCalendarSchedule)? {
        guard sidebarContext == .global,
            state.keepsAddress(tabID), state.isSelectable(tabID, in: selectedSpaceID),
            let site = CalendarPreviewSite(url: state.tree.tab(tabID)?.url),
            site == .google ? previewPreferences.calendarEnabled : previewPreferences.notionCalendar,
            let profile = shownProfileID
        else { return nil }
        let schedule = store.calendar(for: profile)
        return schedule.api == nil ? nil : (site, schedule)
    }

    func connectCalendar(from tabID: UUID, email: String? = nil) {
        guard let schedule = calendarPreview(for: tabID)?.schedule else { return }
        let spaceID = selectedSpaceID
        var signInID: UUID?
        schedule.connect(email: email) { [weak self] url in
            guard let self, store.windows.contains(where: { $0 === self }),
                selectedSpaceID == spaceID, calendarPreview(for: tabID)?.schedule === schedule
            else { return false }
            let previous = selectedTabID
            newTab(url)
            guard let created = selectedTabID else { return false }
            signInID = created
            calendarSignIns[created] = (schedule, previous)
            return true
        } finished: { [weak self] in
            if let signInID { self?.finishCalendarSignIn(signInID) }
        }
    }

    private func finishCalendarSignIn(_ tabID: UUID) {
        guard let signIn = calendarSignIns.removeValue(forKey: tabID),
            let spaceID = state.space(containing: tabID)?.id
        else { return }
        let restore = selectedTabIDs[spaceID] == tabID
        store.edit { $0.removeTab(tabID) }
        if restore {
            let previous = signIn.previous.flatMap { state.isSelectable($0, in: spaceID) ? $0 : nil }
            show(previous, after: nil, in: spaceID)
        }
    }

    func openCalendar(_ url: URL, from tabID: UUID, schedule: GoogleCalendarSchedule, join: Bool = false) {
        guard let preview = calendarPreview(for: tabID), preview.schedule === schedule else { return }
        if join {
            guard schedule.orderedEvents.contains(where: { $0.call == url && $0.canAttend }) else { return }
            newTab(url)
        } else if url == preview.site.editor || schedule.orderedEvents.contains(where: { $0.permalink == url }) {
            select(tabID)
            load(url == preview.site.editor ? url : preview.site.eventURL(for: url), in: tabID)
        }
    }

    func gmailInbox(for tabID: UUID) -> GmailInbox? {
        guard sidebarContext == .global, previewPreferences.gmailEnabled,
            state.keepsAddress(tabID), state.isSelectable(tabID, in: selectedSpaceID),
            let account = GmailAccount(url: state.tree.tab(tabID)?.url), let profile = shownProfileID
        else { return nil }
        return store.gmailInbox(for: account, profile: profile)
    }

    func refreshGmail(_ inbox: GmailInbox, from tabID: UUID) async {
        guard gmailInbox(for: tabID) === inbox, let profile = shownProfileID else { return }
        await inbox.refresh(in: context(for: profile))
    }

    func openGmail(_ url: URL, from tabID: UUID, inbox: GmailInbox) {
        guard gmailInbox(for: tabID) === inbox, inbox.account.messageURL(url.absoluteString) != nil else { return }
        select(tabID)
        load(url, in: tabID)
    }

    private func outlookMailbox(for tabID: UUID, service: OutlookService) -> OutlookMailbox? {
        let enabled = service == .mail ? previewPreferences.outlookMail : previewPreferences.outlookCalendar
        guard sidebarContext == .global, enabled, state.keepsAddress(tabID),
            state.isSelectable(tabID, in: selectedSpaceID)
        else { return nil }
        return OutlookMailbox(url: state.tree.tab(tabID)?.url, service: service)
    }

    func outlookInbox(for tabID: UUID) -> OutlookInbox? {
        guard let mailbox = outlookMailbox(for: tabID, service: .mail), let profile = shownProfileID else { return nil }
        return store.outlookInbox(for: mailbox, profile: profile)
    }

    func outlookCalendar(for tabID: UUID) -> OutlookCalendar? {
        guard let mailbox = outlookMailbox(for: tabID, service: .calendar), let profile = shownProfileID else {
            return nil
        }
        return store.outlookCalendar(for: mailbox, profile: profile)
    }

    func openCalendar(_ url: URL, from tabID: UUID, schedule: OutlookCalendar, join: Bool = false) {
        guard outlookCalendar(for: tabID) === schedule else { return }
        if join {
            guard case .loaded(let events) = schedule.state, events.contains(where: { $0.canAttend && $0.call == url })
            else { return }
            newTab(url)
        } else if schedule.mailbox.allows(url) {
            select(tabID)
            load(url, in: tabID)
        }
    }

    func signInToOutlook(from tabID: UUID, target: any OutlookSignInTarget) {
        guard outlookMailbox(for: tabID, service: target.service) == target.mailbox, shownProfileID == target.profile,
            let window
        else { return }
        if let existing = store.outlookSignIns.first(where: { $0.value.target === target }) {
            show(existing.key)
            return
        }
        guard let request = OutlookAuthorization(mailbox: target.mailbox, service: target.service) else {
            let alert = NSAlert()
            alert.messageText = "Outlook sign-in is unavailable"
            alert.informativeText = "This copy of Ody needs a Microsoft application ID to connect to Outlook."
            alert.beginSheetModal(for: window, completionHandler: nil)
            return
        }
        let tab = makeTab(
            url: URL(string: "https://login.microsoftonline.com/")!,
            title: "Microsoft sign-in", opener: tabID)
        store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
        store.outlookSignIns[tab.id] = (target, request)
        createdDates[tab.id] = .now
        queue(request.url, for: tab.id, awaiting: .creation)
        select(tab.id)
    }

    func openOutlook(_ url: URL, from tabID: UUID, inbox: OutlookInbox) {
        guard outlookInbox(for: tabID) === inbox, inbox.mailbox.allows(url) else { return }
        select(tabID)
        load(url, in: tabID)
    }

    func recentPagesSite(for tabID: UUID) -> RecentPagesSite? {
        guard sidebarContext == .global, state.keepsAddress(tabID), state.isSelectable(tabID, in: selectedSpaceID),
            let site = RecentPagesSite(url: state.tree.tab(tabID)?.url), previewPreferences.isEnabled(site)
        else { return nil }
        return site
    }

    func recentPages(for site: RecentPagesSite, tabID: UUID) async -> [RecentPage] {
        guard recentPagesSite(for: tabID) == site, let profileID = shownProfileID else { return [] }
        let entries = await context(for: profileID).history(
            matching: site == .linear ? "linear.app/" : site.rawValue, maxResults: 100)
        guard !Task.isCancelled, shownProfileID == profileID, recentPagesSite(for: tabID) == site else { return [] }
        return site.documents(in: entries)
    }

    func openRecentPage(_ url: URL, from tabID: UUID) {
        guard let site = recentPagesSite(for: tabID), RecentPagesSite(url: url) == site else { return }
        guard site == .linear else { return newTab(url) }
        select(tabID)
        load(url, in: tabID)
    }

    var adBlocker: AdBlocker { store.adBlocker }
    var space: SidebarSpace? { state.space(selectedSpaceID) }
    var selectedTabID: UUID? { spaceCreation == nil ? selectedTabIDs[selectedSpaceID] : nil }
    var selectedTab: SidebarTab? { selectedTabID.flatMap { state.tree.tab($0) } }
    var presentedTabIDs: [UUID] { selectedTabID.map(state.presentedTabIDs(with:)) ?? [] }
    var page: (any Page)? { selectedTabID.flatMap { pages[$0] } }
    var presentedPages: [any Page] {
        let tabIDs = presentedTabIDs
        return (tabIDs.filter { $0 == selectedTabID } + tabIDs.filter { $0 != selectedTabID }).compactMap { pages[$0] }
    }
    var placeholder: NSImage? { selectedTabID.flatMap(placeholder(for:)) }
    var peek: (any Page)? { peekOwnerID.flatMap { peeks[$0] } }
    var hasPagePreventingClosing: Bool {
        [pages, peeks].contains {
            $0.values.contains { !$0.tabTraits.isDisjoint(with: TabTrait.traitsPreventingClosing) }
        }
    }
    var frontPage: (any Page)? { peek ?? page }

    private func canNavigateBackToReferrer(_ tabID: UUID) -> Bool {
        guard let openerID = state.tree.tab(tabID)?.openerID,
            let openerSpaceID = spaceToShow(openerID), spaces.contains(where: { $0.id == openerSpaceID }),
            let space = state.space(containing: tabID), state.tree.rootID(of: tabID) == space.unpinnedRootID
        else { return false }
        return state.splitViewID(containing: tabID) == nil
    }

    func canGoBack(_ page: (any Page)?) -> Bool {
        guard let page else { return false }
        return page.canGoBack || tabID(of: page.id).map(canNavigateBackToReferrer) == true
    }

    func goBack(_ page: (any Page)?) {
        guard let page else { return }
        if page.canGoBack { return page.goBack() }
        guard let tabID = tabID(of: page.id), canNavigateBackToReferrer(tabID) else { return }
        referrerSelections[tabID] = state.tree.tab(tabID)?.openerID
        close(tabID)
    }
    var dialog: PageDialog? { [peek, page].lazy.compactMap { $0.flatMap { self.dialogs[$0.id]?.last } }.first }
    var permissionRequest: PagePermissionRequest? {
        guard let page = frontPage, answeredPermissionRequest?.pageID != page.id else { return nil }
        return permissionRequests[page.id]?.first
    }
    var extensionRequest: PageExtensionRequest? {
        [peek, page].lazy.compactMap { $0.flatMap { self.extensionRequests[$0.id]?.first } }.first
    }
    var coversWindow: Bool {
        dialog != nil || extensionRequest != nil || commandBar != nil || (peek != nil && showingArchive)
    }
    var profileID: UUID? {
        selectedTabID.flatMap { profile(containing: $0)?.id } ?? shownProfileID
    }
    var shownProfileID: UUID? { little?.profile ?? space?.profileID }

    private func profile(containing tabID: UUID) -> SidebarProfile? {
        little.flatMap { state.profile($0.profile) } ?? state.profile(containing: tabID)
    }
    var windowID: WindowID { WindowID(id) }
    var pageHosts: PageHosts { store.pageHosts }
    private var runtime: PageRuntime { store.runtime }

    private func contextID(_ profileID: UUID) -> ContextID {
        ContextID(profile: ProfileID(profileID), mode: sidebarContext == .incognito ? .incognito : .regular)
    }

    private func key(for tabID: UUID) -> ContentKey? {
        let content = ContentID(tabID)
        return runtime.index.key(of: content)
            ?? profile(containing: tabID).map { ContentKey(context: contextID($0.id), content: content) }
    }

    private func isCreating(_ tabID: UUID) -> Bool {
        key(for: tabID).map { runtime.isCreating($0, for: windowID) } ?? false
    }

    private func holder(of tabID: UUID) -> WindowModel? {
        guard let key = runtime.index.key(of: ContentID(tabID)), runtime.index.contents[key]?.page != nil,
            let holder = runtime.holder(of: key)
        else { return nil }
        return store.windows.first { $0.windowID == holder }
    }

    func presentedTab(_ id: UUID) -> PresentedTab? {
        let contents = state.splitView(id) == nil ? [id] : state.tree[id]?.childIDs ?? []
        guard let first = contents.first, state.tree.tab(first) != nil, let profile = profile(containing: first)
        else { return nil }
        let layout = state.splitView(id).map {
            TabLayout(
                orientation: $0.layoutOrientation == .vertical ? .vertical : .horizontal,
                proportions: Dictionary(
                    uniqueKeysWithValues: $0.itemWidthFactors.map { (ContentID($0.key), Double($0.value)) }))
        }
        return PresentedTab(
            id: TabID(id), context: contextID(profile.id), contents: contents.map { ContentID($0) }, layout: layout)
    }

    func paneAvailability(of tabID: UUID) -> PaneAvailability {
        if let page = pages[tabID] {
            let id = PageID(page.id)
            if page.crash != nil { return .crashed(id) }
            return page.isReadyToDisplay ? .live(id) : .loading(id)
        }
        if let holder = holder(of: tabID), holder !== self { return .held(by: holder.windowID) }
        guard let key = key(for: tabID) else { return .unloaded }
        if runtime.isCreating(key, for: windowID) || awaitedRestoration?.tabID == tabID { return .creating }
        return runtime.failed(key) ? .failed : .unloaded
    }
    var browser: (any Browser)? { profileID.flatMap { browsers[$0] } }
    func profileName(_ id: UUID) -> String { engine.userVisibleName(of: id) ?? "" }
    var profiles: [ProfileState] { store.visibleProfiles(in: engine) }
    var extensions: [BrowserExtension] { profileID.map { engine.browserContext(id: $0).extensions.items } ?? [] }
    func enteredDeveloperMode(for tabID: UUID) {
        guard sidebarContext != .incognito, let profile = profile(containing: tabID) else { return }
        context(for: profile.id).extensions.installJSONFormatterIfNeeded()
    }

    var extensionActions: [ExtensionAction] { browser?.extensionActions ?? [] }

    struct ExtensionPicker {
        let id = UUID()
        var focusedExtension: ExtensionAction.ID?
        var isHosted = false
    }
    var extensionPicker: ExtensionPicker?
    var canShowSiteControls: Bool { ["http", "https", "chrome"].contains(frontPage?.url?.scheme) }

    func openExtensionsPicker() {
        guard canShowSiteControls else { return }
        extensionPicker = ExtensionPicker(focusedExtension: extensionActions.first?.id)
    }

    func moveExtensionPickerFocus(by step: Int) {
        let ids = extensionActions.map(\.id)
        guard let picker = extensionPicker, !ids.isEmpty else { return }
        let index = picker.focusedExtension.flatMap(ids.firstIndex)
        extensionPicker?.focusedExtension = ids[index.map { ($0 + step + ids.count) % ids.count } ?? 0]
    }
    var pinnedExtensionActions: [ExtensionAction] { pinnedExtensionActions(for: profileID) }

    func pinnedExtensionActions(for profileID: UUID?) -> [ExtensionAction] {
        guard let profileID, let actions = browsers[profileID]?.extensionActions else { return [] }
        return actions.filter { $0.pinnedPosition != nil }.sorted { $0.pinnedPosition! < $1.pinnedPosition! }
    }
    var extensionPopup: ExtensionPopup? { browsers.values.lazy.compactMap(\.extensionPopup).first }
    var promptedPermissionRequest: PagePermissionRequest? { permissionRequest ?? answeredPermissionRequest?.request }
    private var peekOwnerID: UUID? { showingArchive ? archivePeekID : selectedTabID }
    var address: URL? { frontPage?.url ?? selectedTab?.url }
    var favorites: [SidebarTab] { state.favorites(for: selectedSpaceID) }
    var pinnedTabs: [SidebarTab] { state.tabs(in: selectedSpaceID, pinned: true) }
    var unpinnedTabs: [SidebarTab] { state.tabs(in: selectedSpaceID, pinned: false) }
    var selectableTabs: [SidebarTab] {
        let entries =
            state.favoriteEntries(for: selectedSpaceID)
            + visiblePinnedRows(in: selectedSpaceID).map(\.entry)
            + state.entries(in: selectedSpaceID, pinned: false)
        return entries.compactMap { entry in
            switch entry {
            case .folder: nil
            case .tab(let tab): tab
            case .splitView(let id, _): focusedTabID(of: id).flatMap(state.tree.tab)
            }
        }
    }
    var canRestoreLastClosed: Bool { reopenableTabID != nil || closedGroups.contains { !$0.steps.isEmpty } }
    func isLittleIdle(since date: Date) -> Bool {
        let tabs = state.tabs(in: selectedSpaceID)
        guard isLittle, !tabs.isEmpty else { return false }
        return tabs.allSatisfy { tab in
            guard let active = lastActiveDates[tab.id], active < date else { return false }
            guard let page = pages[tab.id] else { return true }
            return !page.isAudible && !page.isCameraOn && !page.isMicrophoneOn
        }
    }

    var record: WindowRecord {
        WindowRecord(
            id: id, style: style, selectedSpaceID: selectedSpaceID, sidebarMode: sidebarMode,
            sidebarWidth: sidebarWidth, lastActiveDates: lastActiveDates, createdDates: createdDates,
            collapsedPinnedSpaces: collapsedPinnedSpaces, expandedItems: expandedFolderIDs,
            selectedTabID: selectedTabIDs[selectedSpaceID])
    }

    init(
        id: UUID, style: WindowStyle, engine: any BrowserApplication, store: SidebarStore,
        downloads: DownloadsController, downloadEvents: EngineDownloadEvents, pictureInPicture: PictureInPicture,
        softwareUpdate: SoftwareUpdate, spaceID: UUID, archive: WindowArchive? = nil
    ) {
        self.id = id
        self.style = style
        self.engine = engine
        self.store = store
        self.downloads = downloads
        self.downloadEvents = downloadEvents
        let libraryHost = LibraryWindowHost(archive: archive)
        let presentationSource = LegacyPresentationSource()
        presentation = WindowPresentation(window: WindowID(id), source: presentationSource)
        sidebar = WindowSidebar(window: WindowID(id), queries: sidebarQueries, commands: sidebarCommands)
        libraryModel = LibraryViewModel(
            dependencies: LibraryDependencies(
                downloads: downloads, captures: store.captureLibrary, archive: libraryHost.reader, host: libraryHost
            ))
        self.pictureInPicture = pictureInPicture
        self.softwareUpdate = softwareUpdate
        selectedSpaceID = spaceID
        sidebarMode = store.sidebarViewPreferences.sidebarMode
        sidebarWidth = store.sidebarViewPreferences.sidebarWidth
        libraryHost.model = self
        presentationSource.model = self
        sidebarQueries.model = self
        sidebarCommands.model = self
        focus.page = { [weak self] id in self?.frontPages.first { $0.id == id.rawValue } }
        focus.arbiter.surface = { [weak self] in
            self?.focusSurface ?? FocusSurface(isOpen: false, blockers: [], target: nil, generation: 0)
        }
        loadExtensions()
    }

    func restore(_ record: WindowRecord) {
        if state.space(record.selectedSpaceID) != nil { selectedSpaceID = record.selectedSpaceID }
        sidebarMode = record.sidebarMode
        sidebarWidth = record.sidebarWidth
        lastActiveDates = record.lastActiveDates
        createdDates = record.createdDates
        collapsedPinnedSpaces = record.collapsedPinnedSpaces
        expandedFolderIDs = record.expandedItems.filter { state.tree.folder($0) != nil }
        guard let profileID = space?.profileID else { return openCommandBar(.newTab) }
        awaitedRestoration = (profileID, record.selectedTabID)
        if let tabID = record.selectedTabID, RestoreWindowsPreference.restoresLastSession,
            state.isSelectable(tabID, in: selectedSpaceID),
            store.sessionRestoration.lastSession.keys.contains(where: {
                $0.itemId == tabID && $0.browser.contextID == profileID
            })
        {
            selectedTabIDs[selectedSpaceID] = tabID
        }
    }

    var awaitsPage: Bool {
        guard let tabID = selectedTabID, pages[tabID] == nil else { return false }
        return isCreating(tabID) || awaitedRestoration?.tabID == tabID
    }

    func title(for tab: SidebarTab) -> String {
        guard let url = leftAddress(tab), let page = pages[tab.id] else { return tab.displayTitle }
        let settled = settledLiveTitles[tab.id] ?? settledTitle(of: page)
        let live =
            tab.customTitle ?? settled.map { TidyTitleConfiguration.tidyTitle($0, at: url) ?? $0 } ?? url.host()
            ?? url.absoluteString
        return state.isFavorite(tab.id) || state.splitViewID(containing: tab.id) != nil ? live : "/ " + live
    }

    func leftAddress(_ tab: SidebarTab) -> URL? { leftAddress(tab, page: pages[tab.id]) }

    func liveLeftAddress(_ tab: SidebarTab) -> URL? { leftAddress(tab, page: livePage(for: tab.id)) }

    private func leftAddress(_ tab: SidebarTab, page: (any Page)?) -> URL? {
        guard state.keepsAddress(tab.id), let url = page?.url, !tab.isAt(url) else { return nil }
        return url
    }

    func favicon(for tab: SidebarTab) -> NSImage? {
        livePage(for: tab.id)?.favicon ?? store.savedFavicon(tab.id)
    }

    func liveURL(of tabID: UUID) -> URL? {
        livePage(for: tabID)?.url ?? state.tree.tab(tabID)?.url
    }

    func liveSubtitle(of tab: SidebarTab, at url: URL?) -> String? {
        guard let live = tab.liveURL, let request = state.pullRequest(for: tab.id), let url else { return nil }
        let address = url.absoluteString
        guard address.hasPrefix(live.absoluteString) || address.hasSuffix("pr=" + live.lastPathComponent) else {
            return nil
        }
        return request.subtitle
    }

    func liveTitle(of tabID: UUID) -> String {
        livePage(for: tabID)?.title ?? state.tree.tab(tabID)?.title ?? ""
    }

    private func livePage(for tabID: UUID) -> (any Page)? {
        pages[tabID] ?? runtime.index.key(of: ContentID(tabID)).flatMap { runtime.page(of: $0)?.page }
    }

    func savedFavicon(_ id: UUID) -> NSImage? { store.savedFavicon(id) }

    func isRecording(_ tab: SidebarTab) -> Bool {
        guard let page = livePage(for: tab.id) else { return false }
        return page.isCameraOn || page.isMicrophoneOn
    }

    func isTabCapturing(_ tab: SidebarTab) -> Bool {
        livePage(for: tab.id)?.tabTraits.contains(.tabCapturing) == true
    }

    func canShareThisTab(_ tab: SidebarTab) -> Bool {
        livePage(for: tab.id)?.canShareThisTab == true
    }

    func shareThisTab(_ tabID: UUID) {
        select(tabID)
        livePage(for: tabID)?.shareThisTab()
    }

    func noteFocusedSpace() {
        if sidebarContext == .global, window?.isKeyWindow == true { store.lastFocusedSpaceID = selectedSpaceID }
    }

    func showFirst() {
        if let first = state.firstTabID(in: selectedSpaceID) { select(first) } else { openCommandBar(.newTab) }
    }

    func siteSettings() -> [SiteSetting] {
        guard let page = frontPage, page.securityLevel == .secure, let url = page.url, let context = siteContext
        else { return [] }
        let changed = context.changedSiteSettings(for: url) ?? []
        let pictureInPicture = changed.first { $0.type == .automaticPictureInPicture }?.value
        return changed.filter { $0.type != .automaticPictureInPicture }
            + [SiteSetting(type: .automaticPictureInPicture, value: pictureInPicture == .block ? .block : .allow)]
    }

    func toggle(_ setting: SiteSetting) {
        guard let url = frontPage?.url, let context = siteContext else { return }
        context.setSiteSetting(setting.type, to: setting.value.isAllowed ? .block : .allow, for: url)
    }

    func openAllSiteSettings() {
        guard let tabID = selectedTabID, let url = frontPage?.url, let profile = profile(containing: tabID),
            var components = URLComponents(string: "chrome://settings/content/siteDetails")
        else { return }
        components.queryItems = [URLQueryItem(name: "site", value: url.absoluteString)]
        guard let settings = components.url else { return }
        let context = context(for: profile.id)
        Task { [weak self, id] in
            guard let page = await context.makePage(windowID: id, restoring: nil)?.page, let self else { return }
            guard pages[tabID] != nil else { return page.drop() }
            peek(page, from: tabID)
            page.load(settings)
        }
    }

    func siteSetting(_ type: SiteSettingType, ofPage pageID: UUID) -> SiteSettingValue? {
        guard let tabID = tabID(of: pageID), let url = pages[tabID]?.url,
            let profile = profile(containing: tabID)
        else { return nil }
        return context(for: profile.id).changedSiteSettings(for: url)?.first { $0.type == type }?.value
    }

    private func presentationChanged(_ reason: PresentationChange.Reason = .selection) {
        presentation.show(selectedTabID.map { ContentID($0) }, reason: reason)
        let pages = presentedPages
        let left = shownPages.filter { shown in !pages.contains { $0.id == shown.id } }
        let joined = pages.filter { page in !shownPages.contains { $0.id == page.id } }
        shownPages = pages
        (left + joined).forEach(pictureInPicture.presentationChanged)
        joined.forEach { $0.startObservingThumbnails() }
    }

    private var siteContext: (any BrowserContext)? {
        selectedTabID.flatMap { profile(containing: $0) }.map { context(for: $0.id) }
    }

    private func context(for profileID: UUID) -> any BrowserContext {
        engine.browserContext(id: profileID, type: sidebarContext == .incognito ? .incognito : .normal)
    }

    private func loadExtensions() {
        if let profileID = shownProfileID { _ = engine.browserContext(id: profileID).extensions.items }
    }

    func addExtension() {
        if let url = URL(string: "https://chromewebstore.google.com/category/extensions") { newTab(url) }
    }

    func manageExtensions() {
        if let url = URL(string: "chrome://extensions/") { newTab(url) }
    }

    func runExtension(_ id: ExtensionAction.ID) { browser?.runExtensionAction(id) }

    func togglePin(of action: ExtensionAction) {
        browser?.setExtensionPinned(action.pinnedPosition == nil, id: action.id)
    }

    func showExtensionMenu(for id: ExtensionAction.ID) { browser?.showExtensionMenu(for: id) }

    func closeExtensionPopup() {
        for browser in browsers.values { browser.closeExtensionPopup() }
    }

    func respond(to request: PageExtensionRequest, accepted: Bool) {
        forget(request)
        request.respond(accepted)
    }

    private func forget(_ request: PageExtensionRequest) {
        for (pageID, requests) in extensionRequests where requests.contains(where: { $0 === request }) {
            extensionRequests[pageID] = requests.filter { $0 !== request }
            if extensionRequests[pageID]?.isEmpty == true { extensionRequests[pageID] = nil }
        }
    }

    func ensureBrowsersCreated() {
        for profileID in little.map({ [$0.profile] }) ?? Array(Set(spaces.map(\.profileID))) {
            ensureBrowser(for: profileID)
        }
        subscribeToLittleDownloads()
    }

    private func subscribeToLittleDownloads() {
        guard littleDownloads == nil, let profileID = little?.profile else { return }
        littleDownloads = downloadEvents.listen(toRegularContextOf: profileID) { [weak self] event in
            self?.receiveLittleDownload(event)
        }
    }

    func cancelLittleDownload(_ id: Download.ID) {
        littleDownloads?.cancel(id)
    }

    private func ensureBrowser(for profileID: UUID) {
        let context = contextID(profileID)
        if runtime.openBrowser(for: windowID, in: context) { store.restoreMatcher?.register(windowID, in: context) }
    }

    private func receive(_ restored: [RestoredPage], in profileID: UUID) {
        let matched = store.restoreMatcher?.resolve(
            RestoreBatch(
                window: windowID, context: contextID(profileID),
                sessions: restored.map { TabSessionID(rawValue: $0.lastSessionID) })
        ) { [self] content in state.tree.tab(content.rawValue) != nil && !hasPage(for: content.rawValue) }
        for (index, entry) in restored.enumerated() {
            let owner =
                matched.map { $0[index]?.rawValue }
                ?? store.sessionRestoration.owner(ofTab: entry.lastSessionID, contextID: profileID, windowID: id)?
                .itemId
            guard let owner, state.tree.tab(owner) != nil, !hasPage(for: owner) else {
                entry.page.drop()
                continue
            }
            install(entry.page, for: owner)
        }
        if matched != nil { store.storageCapture() }
        guard let awaited = awaitedRestoration, awaited.profileID == profileID else { return }
        awaitedRestoration = nil
        if let tabID = awaited.tabID, let shownIn = selectedTabIDs.first(where: { $0.value == tabID })?.key {
            if pages[tabID] != nil {
                if shownIn == selectedSpaceID {
                    for shown in presentedTabIDs {
                        markViewed(shown)
                        ensurePage(shown)
                    }
                }
                return
            }
            if !isCreating(tabID) { selectedTabIDs[shownIn] = nil }
        }
        guard selectedTabID == nil, commandBar == nil else { return }
        if let tabID = awaited.tabID, pages[tabID] != nil { select(tabID) } else { openCommandBar(.newTab) }
    }

    private func place(_ page: any Page, isActive: Bool, in profileID: UUID) {
        let shown = isLittle || space?.profileID == profileID ? selectedSpaceID : nil
        guard let spaceID = shown ?? spaces.first(where: { $0.profileID == profileID })?.id else {
            return page.drop()
        }
        let tab = makeTab(url: page.url)
        store.edit { $0.insertTab(tab, atTopOf: spaceID) }
        createdDates[tab.id] = .now
        install(page, for: tab.id)
        if isActive { show(tab.id) }
    }

    func newTab(_ url: URL) {
        let tab = makeTab(url: url)
        store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
        createdDates[tab.id] = .now
        select(tab.id)
    }

    func reusesLittleWindow(for url: URL) -> Bool {
        guard let page, let tab = selectedTab, little?.session.entryPoint.url == url, page.url?.host() == url.host(),
            !page.canGoBack
        else { return false }
        return tab.openerID.flatMap { state.tree.tab($0) } == nil
    }

    func openLittleLink(_ url: URL) {
        let tab = makeTab(url: url, opener: selectedTabID)
        store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
        createdDates[tab.id] = .now
        select(tab.id)
    }

    func openRoutedLink(_ url: URL, in spaceID: UUID, background: Bool = false, from opener: (any Page)? = nil) {
        guard !background else {
            let tab = makeTab(url: url)
            store.edit { $0.insertTab(tab, atTopOf: spaceID) }
            createdDates[tab.id] = .now
            ensurePage(tab.id)
            return announceBackgroundTab(tab.id, from: opener)
        }
        exitLibrary()
        if spaceID != selectedSpaceID { selectSpace(spaceID) }
        newTab(url)
    }

    func viewSource() {
        if let url = frontPage?.url, let source = URL(string: "view-source:" + url.absoluteString) { newTab(source) }
    }

    func viewHistory() {
        if let url = URL(string: "chrome://history/") { newTab(url) }
    }

    func openCommandBar(_ destination: CommandBar.Destination, over anchor: CGRect? = nil) {
        if destination == .currentTab, dialog != nil { return }
        let editing = destination == .currentTab && selectedTabID != nil
        let profileID = editing ? selectedTabID.flatMap { profile(containing: $0)?.id } : shownProfileID
        guard let profileID else { return }
        commandBar?.autocomplete.stop()
        let context = context(for: profileID)
        let bar = CommandBar(
            destination: editing ? .currentTab : .newTab, anchor: anchor, autocomplete: autocomplete(for: context),
            currentURL: editing ? frontPage?.url ?? address : nil, context: context, picks: store.commandBarPicks,
            usesPicks: sidebarContext != .incognito, commands: CommandBarActions.snapshot(for: self),
            profile: store.commandBarProfileStates.state(for: context),
            currentPage: { [weak self] in self?.commandBarCurrentPage }
        ) { [weak self] in self?.commandBarTabs ?? [] }
        bar.perform = { [weak self, destination = bar.destination] in self?.perform($0, in: destination) }
        commandBar = bar
        commandBarSelection = (selectedSpaceID, selectedTabID)
        refreshProfileState(of: bar, in: context)
    }

    private func refreshProfileState(of bar: CommandBar, in context: any BrowserContext) {
        store.commandBarProfileStates.refresh(for: context) { [weak self, weak bar] state in
            guard let bar, self?.commandBar === bar, bar.contextID == context.id else { return }
            bar.update(state)
        }
    }

    private func autocomplete(for context: any BrowserContext) -> any Autocomplete {
        if let cached = autocompletes[context.id] { return cached }
        let autocomplete = context.makeAutocomplete()
        autocompletes[context.id] = autocomplete
        return autocomplete
    }

    var topBarColors: TopBarColorClient { store.topBarColors }
    var keyBindings: KeyBindingsClient { store.keyBindings }

    func trackToolbarPage(_ shown: Bool) {
        store.topBarColors.setTrackedPage(shown ? page : nil, for: ToolbarOwner.window(id))
    }

    func trackPeekToolbarPage(_ page: (any Page)?) {
        store.topBarColors.setTrackedPage(page, for: ToolbarOwner.peek(id))
    }

    func trackPaneToolbarPage(_ tabID: UUID, shown: Bool) {
        store.topBarColors.setTrackedPage(shown ? pages[tabID] : nil, for: ToolbarOwner.pane(id, tabID))
    }

    private enum ToolbarOwner: Hashable {
        case window(UUID)
        case peek(UUID)
        case pane(UUID, UUID)
    }

    func closeCommandBar() {
        endCommandBar()
        if little?.isPresented == false { window?.close() }
    }

    private func endCommandBar() {
        guard let bar = commandBar else { return }
        bar.autocomplete.stop()
        commandBar = nil
        presentation.endPendingPane()
        focus.request(.commandBarDismissed)
    }

    private func updateCommandBarForSelection() {
        guard let bar = commandBar, let opened = commandBarSelection,
            opened.spaceID != selectedSpaceID || opened.tabID != selectedTabID
        else { return }
        guard opened.tabID == nil, selectedTabID == nil, let profileID = shownProfileID else {
            return closeCommandBar()
        }
        commandBarSelection = (selectedSpaceID, nil)
        let context = context(for: profileID)
        bar.changeSpace(
            to: context, autocomplete: autocomplete(for: context), commands: CommandBarActions.snapshot(for: self),
            profile: store.commandBarProfileStates.state(for: context))
        refreshProfileState(of: bar, in: context)
    }

    var commandBarCurrentPage: CommandBarRanking.Page? {
        guard let url = address else { return nil }
        let tab = peek == nil ? selectedTab : nil
        let title = tab?.customTitle ?? frontPage?.title ?? tab?.title ?? ""
        return CommandBarRanking.Page(
            url: url, title: title.isEmpty ? url.host() ?? CommandBarRanking.readable(url) : title, tab: tab,
            isCurrent: true)
    }

    var commandBarTabs: [CommandBarRanking.Tab] {
        guard let space, !isLittle else { return [] }
        let others = spaces.filter { $0.profileID == space.profileID && $0.id != space.id }
        let tabs: [(SidebarTab, String?)] =
            state.selectableTabs(in: space.id).map { ($0, nil) }
            + others.flatMap { other in state.tabs(in: other.id).map { ($0, other.name) } }
        return tabs.compactMap { tab, spaceName in
            if let splitID = state.splitViewID(containing: tab.id), focusedTabID(of: splitID) != tab.id { return nil }
            guard !presentedTabIDs.contains(tab.id), let url = livePage(for: tab.id)?.url ?? tab.url else {
                return nil
            }
            var row = CommandBarRanking.Tab(
                tab: tab, url: url, spaceName: spaceName, activeAt: lastActiveDates[tab.id] ?? createdDates[tab.id],
                isVisible: store.windows.contains { $0.presentedTabIDs.contains(tab.id) },
                saveLevel: state.keepsAddress(tab.id) ? folderDepth(of: tab.id) : nil)
            row.isSplitView = state.splitViewID(containing: tab.id) != nil
            return row
        }
    }

    private func folderDepth(of id: UUID) -> Int {
        var depth = 0
        var parentID = state.tree[id]?.parentID
        while let id = parentID, let parent = state.tree[id], parent.parentID != nil {
            depth += 1
            parentID = parent.parentID
        }
        return depth
    }

    private func perform(_ action: CommandBar.Action, in destination: CommandBar.Destination) {
        let paneIndex = commandBar?.anchor == nil ? emptySplitViewPaneIndex : nil
        let orientation = SidebarSplitViewData.LayoutOrientation(presentation.pending?.orientation ?? .horizontal)
        endCommandBar()
        switch action {
        case .switchTo(let tabID):
            guard let anchorID = selectedTabID, paneIndex != nil,
                state.canOpenInSplitView(tabID, beside: anchorID, in: selectedSpaceID)
            else { return show(tabID) }
            editSplitView(taking: [anchorID, tabID]) {
                $0.openInSplitView(
                    tabID, beside: anchorID, in: self.selectedSpaceID, at: paneIndex, orientation: orientation)
            }
            select(tabID)
        case .open(let url, background: false) where paneIndex != nil, .openInSplitView(let url):
            guard !isLittle, let anchorID = selectedTabID,
                state.canAddSplitViewPane(beside: anchorID, in: selectedSpaceID)
            else { return newTab(url) }
            let tab = makeTab(url: url)
            let spaceID = selectedSpaceID
            editSplitView(taking: [anchorID]) {
                $0.insertTab(tab, atTopOf: spaceID)
                $0.openInSplitView(tab.id, beside: anchorID, in: spaceID, at: paneIndex, orientation: orientation)
            }
            createdDates[tab.id] = .now
            select(tab.id)
        case .open(let url, background: true) where !isLittle:
            let tab = makeTab(url: url)
            store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
            createdDates[tab.id] = .now
            ensurePage(tab.id)
            announceBackgroundTab(tab.id, from: frontPage)
        case .runCommand(let command):
            execute(command)
        case .open(let url, _):
            guard destination == .currentTab, let tabID = selectedTabID else { return newTab(url) }
            if let peek {
                peek.load(url)
                focus.request(.navigation, page: PageID(peek.id))
                return
            }
            if routesToLittleWindow(url, from: tabID) { return openLittleWindow(.internalLink(url), nil) }
            if let route = route(for: url, from: tabID) { return openRoutedLink(url, in: route.spaceID) }
            if navigationPolicy(for: tabID, to: url) == .newPage { return newTab(url) }
            load(url, in: tabID)
        }
    }

    private func load(_ url: URL, in tabID: UUID) {
        dequeueNavigation(for: tabID)
        let ensured = key(for: tabID).map { runtime.ensure($0, for: windowID) }
        if let page = pages[tabID] {
            page.load(url)
            focus.request(.navigation, page: PageID(page.id))
            return
        }
        switch ensured {
        case .creating, .joined: queue(url, for: tabID, awaiting: .creation)
        case .deferred: queue(url, for: tabID, awaiting: .handoff)
        default: break
        }
    }

    private func queue(_ url: URL, for tabID: UUID, awaiting wait: QueuedNavigation.Wait) {
        dequeueNavigation(for: tabID)
        queuedNavigations[tabID] = QueuedNavigation(url: url, wait: wait)
    }

    @discardableResult
    private func dequeueNavigation(for tabID: UUID) -> QueuedNavigation? {
        store.windows.compactMap { $0.queuedNavigations.removeValue(forKey: tabID) }.first
    }

    private func dropLeftNavigations() {
        guard !queuedNavigations.isEmpty else { return }
        let presented = presentedTabIDs
        queuedNavigations = queuedNavigations.filter { $0.value.wait == .creation || presented.contains($0.key) }
    }

    var allLivePages: [any Page] { store.windows.flatMap { $0.pages.values } }

    private func execute(_ command: CommandAction) {
        let dismissBarWindow = little?.isPresented == false
        switch command.kind {
        case .menuItem(let id):
            if let item = CommandBarActions.menuItem(withTypeTravelID: id), let action = item.action {
                NSApp.sendAction(action, to: item.target, from: item)
            }
        case .openPreferencePane(let pane):
            (NSApp.delegate as? ApplicationDelegate)?.showSettingsPane(pane)
        case .openChromiumSettings(let page):
            (NSApp.delegate as? ApplicationDelegate)?.openChromiumSettings(
                page, in: shownProfileID ?? SidebarProfile.defaultID)
        case .openAirTrafficControl:
            (NSApp.delegate as? ApplicationDelegate)?.showSettingsPane(.links, showAirTrafficControl: true)
        case .focusSpace(let spaceID):
            selectSpace(spaceID)
        case .moveToSpace(let spaceID):
            if let tabID = selectedTabID { moveItems([tabID], toSpace: spaceID) }
        case .browserExtension(let extID):
            runExtension(extID)
        case .addExtension:
            addExtension()
        case .manageExtensions:
            manageExtensions()
        case .renameCurrentTab:
            guard let tabID = selectedTabID, let tab = state.tree.tab(tabID), let window else { break }
            DialogSheet.present(on: window) { [weak self] dismiss in
                TextInputDialog(
                    title: "Rename Tab…", text: tab.displayTitle, placeholder: "Keep it short and sweet!",
                    confirmTitle: "Rename"
                ) { title in
                    self?.renameTab(tabID, to: title)
                    dismiss()
                } onCancel: {
                    dismiss()
                }
            }
        case .duplicateCurrentTab:
            if let tabID = selectedTabID { duplicate(tabID) }
        case .resetCurrentTab:
            resetSelectedTab()
        case .moveToFavorites, .removeFromFavorites:
            toggleFavorite()
        case .muteAllTabs:
            setAllTabsMuted(true)
        case .unmuteAllTabs:
            setAllTabsMuted(false)
        case .convertToHorizontalSplitView, .convertToVerticalSplitView:
            if let tabID = selectedTabID, let splitID = state.splitViewID(containing: tabID) {
                flipSplitViewLayoutOrientation(splitID)
            }
        case .undoAction:
            window?.undoManager?.undo()
        case .redoAction:
            window?.undoManager?.redo()
        }
        if dismissBarWindow { window?.close() }
    }

    private func setAllTabsMuted(_ muted: Bool) {
        var changed: [UUID] = []
        for model in store.windows {
            for (tabID, page) in model.pages where muted ? (page.isAudible && !page.isMuted) : page.isMuted {
                page.isMuted = muted
                changed.append(tabID)
            }
        }
        guard !changed.isEmpty else { return }
        let status: SidebarTab.MuteStatus = muted ? .mute : .allowAudio
        store.edit { state in for tabID in changed { state.setMuteStatus(tabID, to: status) } }
    }

    func select(_ tabID: UUID, restoring sessionID: PageSessionID? = nil, keepingMultiSelection: Bool = false) {
        guard state.isSelectable(tabID, in: selectedSpaceID) else { return }
        if !keepingMultiSelection { multiSelection = SidebarMultiSelection() }
        cancelSpaceCreation()
        guard selectedTabID != tabID else { return }
        library = nil
        let presented = state.presentedTabIDs(with: tabID)
        noteSelection(of: tabID, after: selectedTabID)
        if let current = selectedTabID, !presented.contains(current) {
            scheduleDepartingPeek(leaving: current, goingTo: tabID, in: selectedSpaceID)
            for leaving in presentedTabIDs {
                placeholders[leaving] = nil
                handOff(leaving)
            }
        }
        selectedTabIDs[selectedSpaceID] = tabID
        for shown in presented {
            markViewed(shown)
            ensurePage(shown, restoring: shown == tabID ? sessionID : nil)
        }
    }

    private func scheduleDepartingPeek(leaving oldTabID: UUID, goingTo newTabID: UUID, in spaceID: UUID) {
        let collapsedOld = Set(state.folderAncestors(of: oldTabID).filter { !expandedFolderIDs.contains($0) })
        guard !collapsedOld.isEmpty else { return }
        let collapsedNew = Set(state.folderAncestors(of: newTabID).filter { !expandedFolderIDs.contains($0) })
        guard !collapsedOld.subtracting(collapsedNew).isEmpty else { return }
        var held = Set(state.presentedTabIDs(with: oldTabID))
        if let splitID = state.splitViewID(containing: oldTabID) { held.insert(splitID) }
        departingPeekTargets[spaceID, default: []].formUnion(held)
        departingPeekTasks[spaceID]?.cancel()
        departingPeekTasks[spaceID] = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.departingPeekTargets[spaceID] = nil
            self?.departingPeekTasks[spaceID] = nil
        }
    }

    private func noteSelection(of tabID: UUID, after current: UUID?) {
        let presented = state.presentedTabIDs(with: tabID)
        deselectedTabIDs.subtract(presented)
        reopenableTabID = nil
        if !openerPool.contains(tabID) {
            openerPool = []
        } else if state.isPinned(tabID) || state.isFavorite(tabID) {
            openerPool = [tabID]
        }
        if current.map({ !presented.contains($0) }) ?? true { previousTabID = current }
    }

    private func makeTab(url: URL?, title: String = "", opener openerID: UUID? = nil, peekOwner: UUID? = nil)
        -> SidebarTab
    {
        let before = peekOwner ?? openerID ?? selectedTabID
        let tab = SidebarTab(
            id: UUID(), title: title, url: url, viewedAt: .now, openerID: openerID, activeTabBeforeCreationID: before)
        if let peekOwner {
            openerPool = [peekOwner, tab.id]
        } else if let openerID {
            openerPool.formUnion([openerID, tab.id])
        } else {
            openerPool = Set([before, tab.id].compactMap { $0 })
        }
        return tab
    }

    private func show(_ next: UUID?, after previous: UUID?, in spaceID: UUID) {
        selectedTabIDs[spaceID] = next
        guard spaceID == selectedSpaceID else { return }
        if let next {
            noteSelection(of: next, after: previous)
            state.presentedTabIDs(with: next).forEach(markViewed)
        }
        ensurePresentedPages()
    }

    var multiSelectedItemIDs: [UUID] {
        guard multiSelection != SidebarMultiSelection() else { return [] }
        let visible =
            visiblePinnedRows(in: selectedSpaceID).map(\.id) + state.unpinnedRows(in: selectedSpaceID).map(\.id)
        let ids = visible.filter {
            state.splitView($0) == nil && state.splitViewID(containing: $0) == nil
                && ($0 == selectedTabID || multiSelection.contains($0))
        }
        return ids.count > 1 ? ids : []
    }

    var multiSelectedTabIDs: [UUID] {
        let ids = multiSelectedItemIDs.filter { state.tree.tab($0) != nil }
        return ids.count > 1 ? ids : []
    }

    func clearMultiSelection() {
        multiSelection = SidebarMultiSelection()
    }

    private func isMultiSelectable(_ itemID: UUID) -> Bool {
        guard state.space(containingItem: itemID)?.id == selectedSpaceID else { return false }
        if state.tree.folder(itemID) != nil { return true }
        return state.tree.tab(itemID) != nil && state.splitViewID(containing: itemID) == nil
    }

    func toggleMultiSelection(_ itemID: UUID) {
        guard isMultiSelectable(itemID) else { return }
        guard itemID == selectedTabID else { return multiSelection.toggle(itemID) }
        guard let next = multiSelectedTabIDs.first(where: { $0 != itemID }) else { return }
        multiSelection.remove(itemID)
        multiSelection.remove(next)
        select(next, keepingMultiSelection: true)
    }

    func extendMultiSelection(to itemID: UUID) {
        let anchor = multiSelection.anchorID.flatMap { isMultiSelectable($0) ? $0 : nil } ?? selectedTabID
        guard let anchor, isMultiSelectable(anchor), isMultiSelectable(itemID),
            state.isPinnedItem(anchor) == state.isPinnedItem(itemID)
        else { return }
        let pinned = state.isPinnedItem(anchor)
        let rows =
            (pinned ? visiblePinnedRows(in: selectedSpaceID) : state.unpinnedRows(in: selectedSpaceID))
            .map(\.id).filter(isMultiSelectable)
        guard let from = rows.firstIndex(of: anchor), let to = rows.firstIndex(of: itemID) else { return }
        multiSelection.select(range: Array(rows[min(from, to)...max(from, to)]))
    }

    func archiveTabs(_ tabIDs: [UUID]) {
        multiSelection = SidebarMultiSelection()
        let selected = selectedTabID.flatMap { tabIDs.contains($0) ? $0 : nil }
        closeTogether(
            tabIDs.filter { $0 != selected } + (selected.map { [$0] } ?? []),
            undoPrompt: tabIDs.count == 1 ? UndoStrings.archiveTab : UndoStrings.archiveTabs, completionToast: nil)
    }

    func focusedTabID(of splitID: UUID) -> UUID? {
        presentation.focusedContent(of: TabID(splitID))?.rawValue
    }

    func placeholder(for tabID: UUID) -> NSImage? { pages[tabID] == nil ? placeholders[tabID] : nil }

    func activatePresented(_ page: any Page) {
        focus.request(.hostAttached, page: PageID(page.id))
    }

    private var frontPages: [any Page] { Array(pages.values) + Array(peeks.values) }

    private var focusSurface: FocusSurface {
        var blockers: Set<FocusBlocker> = []
        if commandBar != nil { blockers.insert(.commandBar) }
        if dialog != nil { blockers.insert(.dialog) }
        if extensionRequest != nil { blockers.insert(.extensionRequest) }
        if showsSidebarPreview() { blockers.insert(.sidebarPreview) }
        return FocusSurface(
            isOpen: !runtime.isClosing(windowID), blockers: blockers, target: frontPage.map { PageID($0.id) },
            generation: presentation.generation)
    }

    private func ensurePresentedPages() {
        for tabID in presentedTabIDs { ensurePage(tabID) }
    }

    func canOpenInSplitView(_ tabID: UUID) -> Bool {
        selectedTabID.map { state.canOpenInSplitView(tabID, beside: $0, in: selectedSpaceID) } ?? false
    }

    func openInSplitView(_ tabID: UUID) {
        guard let anchorID = selectedTabID, canOpenInSplitView(tabID) else { return }
        editSplitView(taking: [anchorID, tabID]) {
            $0.openInSplitView(tabID, beside: anchorID, in: self.selectedSpaceID)
        }
        select(tabID)
    }

    func canOpenInSplitView(_ tabIDs: [UUID]) -> Bool {
        guard let anchorID = tabIDs.first, tabIDs.count <= SidebarSplitViewData.maxNumberSplit else { return false }
        return tabIDs.dropFirst().allSatisfy { state.canJoinSplitView($0, of: anchorID, in: selectedSpaceID) }
    }

    func openInSplitView(_ tabIDs: [UUID]) {
        guard let anchorID = tabIDs.first, let last = tabIDs.last, canOpenInSplitView(tabIDs) else { return }
        let spaceID = selectedSpaceID
        editSplitView(taking: tabIDs) { state in
            for tabID in tabIDs.dropFirst() { state.openInSplitView(tabID, beside: anchorID, in: spaceID) }
        }
        select(last)
    }

    private func combineAnchor(_ rowID: UUID) -> UUID? {
        state.splitView(rowID) != nil ? state.tree[rowID]?.childIDs.first : rowID
    }

    func canCombineIntoSplitView(_ tabID: UUID, onto rowID: UUID) -> Bool {
        combineAnchor(rowID).map { state.canJoinSplitView(tabID, of: $0, in: selectedSpaceID) } ?? false
    }

    func combineIntoSplitView(_ tabID: UUID, onto rowID: UUID, last: Bool) {
        guard let anchorID = combineAnchor(rowID),
            state.canOpenInSplitView(tabID, beside: anchorID, in: selectedSpaceID)
        else { return }
        let spaceID = selectedSpaceID
        store.edit { $0.openInSplitView(tabID, beside: anchorID, in: spaceID, at: last ? nil : 0) }
        select(tabID)
    }

    func combinedTabIDs(_ tabIDs: [UUID], onto rowID: UUID) -> [UUID] {
        guard !tabIDs.contains(rowID), let anchorID = combineAnchor(rowID) else { return [] }
        let panes = state.splitViewID(containing: anchorID).map { state.tree[$0]?.childIDs.count ?? 0 } ?? 1
        return Array(
            tabIDs.filter { state.canJoinSplitView($0, of: anchorID, in: selectedSpaceID) }
                .prefix(max(SidebarSplitViewData.maxNumberSplit - panes, 0)))
    }

    func combineIntoSplitView(_ tabIDs: [UUID], onto rowID: UUID, last: Bool) {
        let tabIDs = combinedTabIDs(tabIDs, onto: rowID)
        guard let anchorID = combineAnchor(rowID), let first = tabIDs.first else { return }
        let spaceID = selectedSpaceID
        store.edit { state in
            for (index, tabID) in tabIDs.enumerated() {
                state.openInSplitView(tabID, beside: anchorID, in: spaceID, at: last ? nil : index)
            }
        }
        select(first)
    }

    func openDroppedLink(_ url: URL, into parentID: UUID, at index: Int?) {
        guard state.tree.folder(parentID)?.gitHub == nil, let spaceID = state.space(containingItem: parentID)?.id else {
            return
        }
        let tab = makeTab(url: url)
        store.edit {
            $0.appendTab(tab, in: spaceID)
            $0.moveItem(tab.id, into: parentID, at: index)
        }
        createdDates[tab.id] = .now
        ensurePage(tab.id)
    }

    func canDropLink(inSplitView splitID: UUID) -> Bool {
        guard state.splitView(splitID) != nil, let anchorID = state.tree[splitID]?.childIDs.first else { return false }
        return state.canAddSplitViewPane(beside: anchorID, in: selectedSpaceID)
    }

    func openDroppedLink(_ url: URL, inSplitView splitID: UUID, last: Bool) {
        guard canDropLink(inSplitView: splitID), let anchorID = state.tree[splitID]?.childIDs.first else { return }
        let tab = makeTab(url: url)
        let spaceID = selectedSpaceID
        store.edit {
            $0.appendTab(tab, in: spaceID)
            $0.openInSplitView(tab.id, beside: anchorID, in: spaceID, at: last ? nil : 0)
        }
        createdDates[tab.id] = .now
        ensurePage(tab.id)
    }

    private func editSplitView(taking tabIDs: [UUID], _ change: (inout SidebarState) -> Void) {
        let spaceID = selectedSpaceID
        var copies: [(original: UUID, copy: UUID)] = []
        store.edit { state in
            for tabID in tabIDs {
                if let copy = state.takeIntoSplitView(tabID, in: spaceID) { copies.append((tabID, copy)) }
            }
            change(&state)
        }
        for (original, copy) in copies {
            createdDates[copy] = .now
            if let url = livePage(for: original)?.url { queue(url, for: copy, awaiting: .creation) }
            ensurePage(copy)
        }
    }

    func setSplitViewIcon(_ splitID: UUID, to icon: String?) {
        store.edit { $0.updateSplitView(splitID) { $0.icon = icon } }
    }

    func resetSplitViewNameAndIcon(_ splitID: UUID) {
        store.edit { $0.resetSplitViewNameAndIcon(splitID) }
    }

    func duplicateSplitView(_ splitID: UUID) {
        var tabIDs: [UUID] = []
        store.edit { tabIDs = $0.duplicateSplitView(splitID) }
        for tabID in tabIDs {
            createdDates[tabID] = .now
            ensurePage(tabID)
        }
    }

    func moveItem(_ itemID: UUID, toSpace spaceID: UUID) {
        moveItems([itemID], toSpace: spaceID)
    }

    func moveItems(_ itemIDs: [UUID], toSpace spaceID: UUID, closingWindow: Bool = false) {
        let standalone = sidebarContext == .standalone || isLittle
        let itemIDs = itemIDs.filter { canMoveItem($0, toSpace: spaceID) }
        guard !itemIDs.isEmpty, let space = state.space(spaceID), !standalone || state.isGlobal(spaceID) else { return }
        let tabIDs = itemIDs.flatMap { id in state.tree.tab(id) != nil ? [id] : state.tree.tabs(under: id).map(\.id) }
        let focused = presentedTabIDs.contains(where: tabIDs.contains) ? selectedTabID : nil
        let crossesProfile = tabIDs.first.map { profile(containing: $0)?.id != space.profileID } ?? false
        let sourceSpaceID = selectedSpaceID
        guard let destination = standalone ? globalWindow(spaceID) : self else { return }
        let move = { [weak self, weak destination] in
            guard let self, let destination else { return }
            let itemIDs = itemIDs.filter { canMoveItem($0, toSpace: spaceID) }
            guard !itemIDs.isEmpty else { return }
            multiSelection = SidebarMultiSelection()
            let lost = tabIDs.filter {
                isLittle && !crossesProfile && pages[$0]?.profileID ?? space.profileID != space.profileID
            }
            if isLittle {
                for case let devTools? in tabIDs.map({ pages[$0]?.devTools }) where devTools.display == .undocked {
                    devTools.setOpen(false)
                }
            }
            if crossesProfile {
                for window in store.windows { window.dropPages(of: tabIDs) }
            } else if standalone {
                for tabID in tabIDs { destination.takePage(of: tabID, from: self) }
            }
            let places = itemIDs.compactMap { id in
                state.tree.location(of: id).map { (id: id, parentID: $0.parentID, index: $0.index) }
            }
            let splits = Set(places.map(\.parentID)).compactMap { id -> ClosedSplitView? in
                guard let data = state.splitView(id), let place = state.tree.location(of: id) else { return nil }
                return ClosedSplitView(
                    id: id, data: data, parentID: place.parentID, index: place.index,
                    tabIDs: state.tree[id]?.childIDs ?? [], focusedTabID: nil)
            }
            store.edit { $0.move(itemIDs, toSpace: spaceID) }
            if !standalone {
                undoManager?.registerUndos(
                    [.moveItems(places, splits: splits)],
                    places.count == 1 ? UndoStrings.moveItem : UndoStrings.moveItems)
            }
            if let focused {
                selectedTabIDs[sourceSpaceID] = nil
                destination.selectSpace(spaceID)
                destination.select(focused)
            } else if !standalone, itemIDs.count > 1, let first = tabIDs.first {
                present(.itemsMoved(first), at: .window)
            }
            guard standalone else { return }
            destination.bringToFront()
            if closingWindow { Task { [weak window] in window?.close() } }
            if isLittle { littlePageMoved(losing: lost, in: destination) }
        }
        if crossesProfile {
            if standalone { destination.bringToFront() }
            ProfileDialogUtils.confirmMove(tabCount: tabIDs.count, to: space.name, in: destination, proceed: move)
        } else {
            move()
        }
    }

    func moveAllItemsToGlobalWindow(toSpace spaceID: UUID) {
        moveItems(state.entries(in: selectedSpaceID, pinned: false).map(\.id), toSpace: spaceID, closingWindow: true)
    }

    func moveFavorite(_ tabID: UUID, toProfile profileID: UUID) {
        guard state.isFavorite(tabID), profile(containing: tabID)?.id != profileID,
            let spaceID = state.spaces.first(where: { $0.profileID == profileID })?.id
        else { return }
        let shown = presentedTabIDs.contains(tabID)
        ProfileDialogUtils.confirmMove(tabCount: 1, to: profileName(profileID), in: self) { [weak self] in
            guard let self, state.isFavorite(tabID) else { return }
            for window in store.windows { window.dropPages(of: [tabID]) }
            store.edit { $0.moveFavorite(tabID, toProfile: profileID) }
            for (otherSpaceID, selected) in selectedTabIDs where selected == tabID {
                selectedTabIDs[otherSpaceID] = nil
            }
            guard shown else { return }
            selectSpace(spaceID)
            select(tabID)
        }
    }

    func canMoveItem(_ itemID: UUID, toSpace spaceID: UUID) -> Bool {
        guard state.tree[itemID]?.container == nil, state.space(spaceID) != nil else { return false }
        return state.space(containingItem: itemID)?.id != spaceID
    }

    func separateFromSplitView(_ tabID: UUID) {
        store.edit { $0.removeFromSplitView([tabID]) }
        select(tabID)
    }

    func separateAllSplitViewChildren(_ splitID: UUID) {
        store.edit { $0.separateAllSplitViewChildren(splitID) }
    }

    var splitViewLayoutOrientation: SidebarSplitViewData.LayoutOrientation {
        SidebarSplitViewData.LayoutOrientation(presentation.orientation)
    }

    func acceptSplitViewDrop(of tabID: UUID) {
        guard let proposed = proposedSplitViewDropTarget else { return }
        proposedSplitViewDropTarget = nil
        let presented = presentedTabIDs
        let spaceID = selectedSpaceID
        if presented.contains(tabID) {
            guard case .insertContent(let index) = proposed.target, !state.isFavorite(tabID) else { return }
            return addSplitViewPane(at: index > 0 ? 0 : 1, orientation: proposed.layoutOrientation)
        }
        if case .replaceContent = proposed.target, presented.count < 2 {
            guard !state.isFavorite(tabID), state.space(containing: tabID)?.id != spaceID,
                let unpinnedRootID = space?.unpinnedRootID
            else { return show(tabID) }
            return confirmingProfileChange(of: [tabID], into: unpinnedRootID) { [self] in
                store.edit { $0.moveItem(tabID, into: unpinnedRootID, at: 0) }
                show(tabID)
            }
        }
        guard let anchorID = selectedTabID, let unpinnedRootID = space?.unpinnedRootID else { return }
        let arrives = !state.isFavorite(tabID) && state.space(containing: tabID)?.id != spaceID
        confirmingProfileChange(of: arrives ? [tabID] : [], into: unpinnedRootID) { [self] in
            switch proposed.target {
            case .insertContent(let index):
                editSplitView(taking: [anchorID, tabID]) {
                    if arrives { $0.moveItem(tabID, into: unpinnedRootID, at: 0) }
                    $0.openInSplitView(tabID, beside: anchorID, in: spaceID, at: index)
                    if presented.count == 1, let splitID = $0.splitViewID(containing: tabID) {
                        $0.updateSplitView(splitID) { $0.layoutOrientation = proposed.layoutOrientation }
                    }
                }
            case .replaceContent(let index):
                editSplitView(taking: [tabID]) {
                    if arrives { $0.moveItem(tabID, into: unpinnedRootID, at: 0) }
                    $0.replaceSplitViewPane(presented[index], with: tabID, in: spaceID)
                }
            }
            select(tabID)
        }
    }

    var canAddSplitViewPane: Bool {
        emptySplitViewPaneIndex == nil && !isLittle
            && selectedTabID.map { state.canAddSplitViewPane(beside: $0, in: selectedSpaceID) } ?? false
    }

    func addSplitViewPane(
        at index: Int? = nil, orientation: SidebarSplitViewData.LayoutOrientation = .horizontal
    ) {
        guard canAddSplitViewPane else { return }
        presentation.awaitPane(at: index ?? presentedTabIDs.count, orientation: orientation.tabOrientation)
        openCommandBar(.newTab)
    }

    func switchToSplitViewPane(at index: Int) {
        let tabIDs = presentedTabIDs
        if tabIDs.count > 1, tabIDs.indices.contains(index) { select(tabIDs[index]) }
    }

    func switchToAdjacentSplitViewPane(offset: Int) {
        let tabIDs = presentedTabIDs
        guard tabIDs.count > 1, let index = selectedTabID.flatMap(tabIDs.firstIndex(of:)) else { return }
        select(tabIDs[(index + offset + tabIDs.count) % tabIDs.count])
    }

    func moveSplitViewPane(_ tabID: UUID, by offset: Int) {
        store.edit { $0.moveSplitViewPane(tabID, by: offset) }
    }

    func flipSplitViewLayoutOrientation(_ splitID: UUID) {
        store.edit {
            $0.updateSplitView(splitID) {
                $0.layoutOrientation = $0.layoutOrientation == .horizontal ? .vertical : .horizontal
            }
        }
    }

    func commitPaneProportions(_ proportions: [UUID: CGFloat], of splitID: UUID) -> Bool {
        guard state.splitView(splitID) != nil else { return false }
        store.edit { $0.updateSplitView(splitID) { $0.itemWidthFactors = proportions } }
        return true
    }

    func expandFocusedSplitViewPane() {
        presentation.expandFocused()
    }

    private var movedPinnedTabs: [SidebarTab] {
        (space?.pinnedRootID).map(state.tree.tabs(under:))?.filter { liveLeftAddress($0) != nil } ?? []
    }
    var canResetPinnedTabs: Bool { !movedPinnedTabs.isEmpty }
    func resetPinnedTabs() {
        for tab in movedPinnedTabs { tab.url.map { livePage(for: tab.id)?.load($0) } }
    }

    func selectSplitView(_ splitID: UUID) {
        if let tabID = focusedTabID(of: splitID) { select(tabID) }
    }

    private func markViewed(_ tabID: UUID) {
        lastActiveDates[tabID] = .now
        store.markViewed(tabID)
    }

    func markShownViewed() {
        if !showingArchive { presentedTabIDs.forEach(markViewed) }
    }

    private var recentTabIDs: [UUID] {
        let dates = createdDates.merging(lastActiveDates) { $1 }
        var tabIDs = dates.keys.sorted { dates[$0]! > dates[$1]! }
        if let selectedTabID {
            tabIDs.removeAll { $0 == selectedTabID }
            tabIDs.insert(selectedTabID, at: 0)
        }
        tabIDs.removeAll(where: deselectedTabIDs.contains)
        var cards = Set<UUID>()
        return tabIDs.filter { state.tree.tab($0) != nil && profile(containing: $0)?.id == shownProfileID }
            .compactMap { tabID in
                let card = state.splitViewID(containing: tabID).flatMap(focusedTabID(of:)) ?? tabID
                return cards.insert(card).inserted ? card : nil
            }
    }

    func highlightAdjacentRecentTab(_ target: ModalItemSwitcher.Target) {
        closeCommandBar()
        guard modalItemSwitcher == nil,
            let switcher = ModalItemSwitcher(itemIDs: recentTabIDs, currentID: selectedTabID, target: target)
        else { return }
        presentedTabIDs.forEach { pages[$0]?.requestThumbnail() }
        peek?.requestThumbnail()
        modalItemSwitcher = switcher
    }

    func dismissModalItemSwitcher(selecting tabID: UUID? = nil) {
        guard modalItemSwitcher != nil else { return }
        modalItemSwitcher = nil
        if let tabID { show(tabID) }
    }

    private func updateModalItemSwitcher(closing tabID: UUID) {
        guard let switcher = modalItemSwitcher else { return }
        let tabIDs = recentTabIDs.filter { $0 != tabID }
        if tabIDs.isEmpty { dismissModalItemSwitcher() } else { switcher.update(itemIDs: tabIDs) }
    }

    private func webContentDidConsume(
        keyCode: UInt16, modifierFlags: NSEvent.ModifierFlags, type: KeyEventType, pageID: UUID
    ) {
        if keyCode == kVK_Escape {
            guard page?.id == pageID || peek?.id == pageID else { return }
            if type == .rawKeyDown { pagesConsumingEscape.insert(pageID) }
            if type == .char {
                escapeKeyPressed(consumedKeyDown: pagesConsumingEscape.remove(pageID) != nil, by: pageID)
            }
            return
        }
        guard type == .rawKeyDown, page?.id == pageID || peek?.id == pageID,
            !modifierFlags.isDisjoint(with: ARCKeyboardShortcut.modifierMask),
            let shortcut = ARCKeyboardShortcut(keyCode: keyCode, modifiers: modifierFlags),
            let binding = keyBindings.state.shortcutToBinding[shortcut],
            binding.priority == .promptAfterConsumedByWebView,
            let item = NSApplication.shared.mainMenu?.firstItem(with: shortcut)
        else { return }
        item.menu?.update()
        guard item.isEnabled else { return }
        if queuedHotkey === item {
            queuedHotkey = nil
            if let action = item.action { NSApplication.shared.sendAction(action, to: item.target, from: item) }
            return
        }
        present(
            .webContentConsumedHotkey(binding.id, shortcut: shortcut, title: item.title), at: .windowContent(pageID))
        queuedHotkey = item
    }

    func present(_ type: ToastType, at location: WindowToast.Location) {
        dismissToast()
        let toast = WindowToast(type: type, location: location)
        self.toast = toast
        hoversToast = false
        toastRemoval = Task { [weak self] in
            repeat {
                try? await Task.sleep(for: .seconds(type.visibilityDuration), tolerance: .zero)
            } while !Task.isCancelled && self?.holds(toast) == true
            if !Task.isCancelled, self?.toast?.id == toast.id { self?.dismissToast() }
        }
    }

    private func holds(_ toast: WindowToast) -> Bool {
        guard case .backgroundTabCreated = toast.type else { return false }
        return hoversToast
    }

    private func announceBackgroundTab(_ tabID: UUID, from page: (any Page)?) {
        let space = state.space(containing: tabID).flatMap { $0.id == selectedSpaceID ? nil : $0 }
        guard sidebarMode == .noChrome || space != nil else { return }
        let location: WindowToast.Location =
            if let page, page.id != self.page?.id || presentation.slots.count > 1 { .windowContent(page.id) } else {
                .contentCard
            }
        present(.backgroundTabCreated(tabID, space: space?.name), at: location)
    }

    func dismissToast() {
        toastRemoval?.cancel()
        toast = nil
        queuedHotkey = nil
    }

    func editShortcut(of toast: WindowToast) {
        guard case .webContentConsumedHotkey(let identifier?, _, _) = toast.type else { return }
        dismissToast()
        store.showShortcut(identifier)
    }

    func snapshot(for tab: SidebarTab) -> NSImage? {
        livePage(for: tab.id).flatMap(store.contentSnapshots.snapshot(of:)) ?? modalItemSwitcher?.keptSnapshots[tab.id]
    }

    func peekSnapshot(for tab: SidebarTab) -> NSImage? {
        peeks[tab.id].flatMap(store.contentSnapshots.snapshot(of:))
    }

    func selectAdjacentTab(_ offset: Int) {
        let tabs = selectableTabs
        guard let last = tabs.indices.last else { return }
        guard let selectedTabID, let index = tabs.firstIndex(where: { $0.id == selectedTabID }) else {
            return select(tabs[offset > 0 ? 0 : last].id)
        }
        select(tabs[(index + offset + tabs.count) % tabs.count].id)
    }

    func selectTab(at index: Int) {
        let tabs = selectableTabs
        if tabs.indices.contains(index) { select(tabs[index].id) }
    }

    func selectAdjacentSpace(_ offset: Int, canWrapAround: Bool = true) {
        let spaces = spaces
        guard let index = spaces.firstIndex(where: { $0.id == selectedSpaceID }),
            canWrapAround || spaces.indices.contains(index + offset)
        else { return }
        selectSpace(at: (index + offset + spaces.count) % spaces.count)
    }

    func selectSpace(at index: Int) {
        guard spaces.indices.contains(index) else { return }
        exitLibrary()
        selectSpace(spaces[index].id)
    }

    func selectSpace(_ spaceID: UUID) {
        guard spaces.contains(where: { $0.id == spaceID }) else { return }
        cancelSpaceCreation()
        guard spaceID != selectedSpaceID else { return }
        multiSelection = SidebarMultiSelection()
        let current = selectedTabID
        selectedSpaceID = spaceID
        if let shown = selectedTabID { noteSelection(of: shown, after: current) }
        ensurePresentedPages()
        presentedTabIDs.forEach(markViewed)
        store.windowStateChanged()
    }

    func showSelected() {
        for tabID in presentedTabIDs
        where pages[tabID] == nil && hasPage(for: tabID) {
            ensurePage(tabID)
        }
    }

    func beginSpaceCreation(after spaceID: UUID? = nil, moving itemIDs: [UUID] = []) {
        guard spaceCreation == nil, sidebarContext == .global, let space else { return }
        closeCommandBar()
        library = nil
        spaceCreation = SpaceCreationState(insertAfter: spaceID, profileID: space.profileID, moving: itemIDs)
    }

    var spaceCreationIndex: Int? {
        guard let creation = spaceCreation else { return nil }
        let spaces = state.spaces
        return creation.insertAfter.flatMap { id in spaces.firstIndex { $0.id == id } }.map { $0 + 1 } ?? spaces.count
    }

    func updateSpaceCreation(_ change: (inout SpaceCreationState) -> Void) {
        guard var creation = spaceCreation else { return }
        change(&creation)
        spaceCreation = creation
    }

    func cancelSpaceCreation() {
        guard let creation = spaceCreation else { return }
        if creation.phase == .animating { return completeSpaceCreation(selecting: false) }
        spaceCreation = nil
    }

    func triggerSpaceCreation() {
        guard spaceCreation?.canCreate == true, spaceCreation?.phase == .editing else { return }
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return completeSpaceCreation() }
        updateSpaceCreation { $0.phase = .animating }
    }

    func completeSpaceCreation(selecting: Bool = true) {
        guard let creation = spaceCreation, creation.canCreate else { return }
        spaceCreation = nil
        let name = creation.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let profileID = state.profile(creation.profileID)?.id ?? space?.profileID else { return }
        var created: SidebarSpace?
        store.edit {
            created = $0.addSpace(
                name: name, profileID: profileID, icon: creation.icon, theme: creation.spaceStyleEditor.theme,
                after: creation.insertAfter)
        }
        if let created { moveItems(creation.moving, toSpace: created.id) }
        if selecting, let created { selectSpace(created.id) }
    }

    func inheritCollapsedPinnedSpaces(from source: WindowModel) {
        collapsedPinnedSpaces = source.collapsedPinnedSpaces
        expandedFolderIDs = source.expandedFolderIDs
    }

    func togglePinnedSection(of spaceID: UUID) {
        if collapsedPinnedSpaces.remove(spaceID) == nil { collapsedPinnedSpaces.insert(spaceID) }
        store.windowStateChanged()
    }

    func peekedTargets(in spaceID: UUID, includeDeparting: Bool = true) -> Set<UUID> {
        var targets = includeDeparting ? (departingPeekTargets[spaceID] ?? []) : []
        if let selected = selectedTabIDs[spaceID] {
            targets.formUnion(state.presentedTabIDs(with: selected))
            if let splitID = state.splitViewID(containing: selected) { targets.insert(splitID) }
        }
        return targets
    }

    func visiblePinnedRows(in spaceID: UUID, sectionCollapsed: Bool? = nil) -> [SidebarRow] {
        let collapsed = sectionCollapsed ?? collapsedPinnedSpaces.contains(spaceID)
        return state.visiblePinnedRows(
            in: spaceID, expanded: expandedFolderIDs,
            peekedTargets: peekedTargets(in: spaceID, includeDeparting: !collapsed),
            sectionCollapsed: collapsed)
    }

    func isFolderExpanded(_ id: UUID) -> Bool { expandedFolderIDs.contains(id) }

    func toggleFolderExpanded(_ id: UUID) {
        setFolderExpanded(id, !expandedFolderIDs.contains(id))
    }

    func setFolderExpanded(_ id: UUID, _ expanded: Bool) {
        let changed = expanded ? expandedFolderIDs.insert(id).inserted : expandedFolderIDs.remove(id) != nil
        if changed { store.windowStateChanged() }
    }

    var selectedRowID: UUID? { selectedTabID.map { state.splitViewID(containing: $0) ?? $0 } }

    func revealSelectedRow() {
        guard let id = selectedRowID else { return }
        expandAncestors(of: id)
        sidebarReveals += 1
    }

    func renameSelectedRow() {
        guard let id = selectedRowID else { return }
        revealSelectedRow()
        renamingItemID = id
    }

    func setAllFoldersExpanded(_ expanded: Bool) {
        guard let rootID = space?.pinnedRootID else { return }
        let ids = Set(state.tree.descendants(of: rootID).compactMap(\.folder?.id))
        let before = expandedFolderIDs
        if expanded { expandedFolderIDs.formUnion(ids) } else { expandedFolderIDs.subtract(ids) }
        if expandedFolderIDs != before { store.windowStateChanged() }
    }

    func duplicateSelection() {
        let ids = multiSelectedItemIDs.isEmpty ? selectedRowID.map { [$0] } ?? [] : multiSelectedItemIDs
        for id in ids {
            if state.splitView(id) != nil { duplicateSplitView(id) } else if state.tree.tab(id) != nil { duplicate(id) }
        }
    }

    var canResetSelectedTab: Bool { selectedTab.flatMap(liveLeftAddress) != nil }
    func resetSelectedTab() {
        if let tab = selectedTab, let url = tab.url { livePage(for: tab.id)?.load(url) }
    }

    func separatePage(of tabID: UUID) {
        guard state.tree.tab(tabID)?.url != nil else { return }
        if let peek = peeks[tabID] { close(peek: peek, inArchive: false) }
        if let page = pages[tabID] {
            forget(tabID)
            placeholders[tabID] = nil
            let tab = SidebarTab(id: UUID(), title: page.title, url: page.url)
            store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
            createdDates[tab.id] = .now
            reinstall(page, for: tab.id)
            present(.backgroundTabCreated(tab.id, space: nil), at: .contentCard)
        }
        if presentedTabIDs.contains(tabID) { ensurePresentedPages() } else { select(tabID) }
    }

    func expandAncestors(of id: UUID) {
        guard state.isPinnedItem(id) else { return }
        let ancestors = state.folderAncestors(of: id)
        var changed = false
        for folderID in ancestors where expandedFolderIDs.insert(folderID).inserted { changed = true }
        if let spaceID = state.space(containingItem: id)?.id, collapsedPinnedSpaces.remove(spaceID) != nil {
            changed = true
        }
        if changed { store.windowStateChanged() }
    }

    @discardableResult
    func createFolder(in spaceID: UUID, title: String = "", startEditing: Bool = false) -> UUID? {
        guard state.isGlobal(spaceID), let pinnedRootID = state.space(spaceID)?.pinnedRootID else { return nil }
        if spaceID != selectedSpaceID { selectSpace(spaceID) }
        var created: SidebarFolder?
        store.edit { created = $0.createFolder(title: title, in: pinnedRootID) }
        return revealCreatedFolder(created, startEditing: startEditing)
    }

    func toggleGitHubFolder(in spaceID: UUID) {
        guard sidebarContext == .global, state.isGlobal(spaceID), let space = state.space(spaceID),
            let root = space.pinnedRootID
        else { return }
        if let folder = state.gitHubFolders(in: spaceID).first {
            FolderDeletion.confirm(folder, in: self)
            return
        }
        exitLibrary()
        if spaceID != selectedSpaceID { selectSpace(spaceID) }
        var created: SidebarFolder?
        store.edit {
            created = $0.createFolder(
                title: "Pull Requests", icon: "github", gitHub: GitHubLiveFolder(profileID: space.profileID), in: root)
        }
        guard let id = revealCreatedFolder(created, startEditing: false) else { return }
        liveFolderReveal = (id, .now)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(LiveFolderReveal.duration))
            if self?.liveFolderReveal?.id == id { self?.liveFolderReveal = nil }
        }
        refreshLiveFolder(id, manual: true)
    }

    func refreshLiveFolders() {
        guard sidebarContext == .global, state.isGlobal(selectedSpaceID) else { return }
        for folder in state.gitHubFolders(in: selectedSpaceID) { refreshLiveFolder(folder.id, manual: false) }
    }

    func refreshLiveFolder(_ id: UUID, manual: Bool) {
        guard sidebarContext == .global, let folder = state.tree.folder(id) else { return }
        store.liveFolderRefreshes.refresh(folder, in: store, using: engine, manual: manual)
    }

    func toggleLiveFolderFilter(_ filter: GitHubPullRequestFilter, in id: UUID) {
        guard sidebarContext == .global, state.tree.folder(id)?.gitHub != nil else { return }
        store.edit { $0.updateLiveFolder(id) { $0.enabledFilters.formSymmetricDifference([filter]) } }
        refreshLiveFolder(id, manual: true)
    }

    func toggleLiveFolderRepository(_ name: String, in id: UUID) {
        guard sidebarContext == .global, state.tree.folder(id)?.gitHub != nil else { return }
        let current = Set(store.windows.compactMap(\.selectedTabID))
        store.edit { $0.toggleLiveFolderRepository(name, in: id, keeping: current) }
    }

    func newSpaceFromFolder(_ folderID: UUID) {
        let tabIDs = state.tree.tabs(under: folderID).map(\.id)
        let focused = presentedTabIDs.contains(where: tabIDs.contains) ? selectedTabID : nil
        let sourceSpaceID = selectedSpaceID
        var created: SidebarSpace?
        store.edit { created = $0.newSpaceFromFolder(folderID) }
        guard let created else { return }
        multiSelection = SidebarMultiSelection()
        if focused != nil { selectedTabIDs[sourceSpaceID] = nil }
        selectSpace(created.id)
        if let focused { select(focused) }
    }

    func duplicateFolder(_ folderID: UUID) {
        store.edit { $0.duplicateFolder(folderID) }
    }

    @discardableResult
    func createNestedFolder(in parentID: UUID) -> UUID? {
        guard state.canCreateFolder(in: parentID), let spaceID = state.space(containingItem: parentID)?.id else {
            return nil
        }
        exitLibrary()
        if spaceID != selectedSpaceID { selectSpace(spaceID) }
        var created: SidebarFolder?
        store.edit { created = $0.createFolder(in: parentID) }
        return revealCreatedFolder(created, startEditing: true)
    }

    @discardableResult
    func createFolder(wrapping itemIDs: [UUID], title: String = "", startEditing: Bool = true) -> UUID? {
        guard sidebarContext == .global else { return nil }
        let spaceID = selectedSpaceID
        var created: SidebarFolder?
        store.edit { created = $0.createFolder(wrapping: itemIDs, in: spaceID, title: title) }
        return revealCreatedFolder(created, startEditing: startEditing)
    }

    private func revealCreatedFolder(_ folder: SidebarFolder?, startEditing: Bool) -> UUID? {
        guard let folder else { return nil }
        clearMultiSelection()
        expandAncestors(of: folder.id)
        setFolderExpanded(folder.id, true)
        if startEditing { editingFolderID = folder.id }
        return folder.id
    }

    func renameFolder(_ id: UUID, to title: String) {
        store.edit { $0.renameFolder(id, to: title) }
    }

    func setFolderIcon(_ id: UUID, to icon: String?) {
        store.edit { $0.setFolderIcon(id, to: icon) }
    }

    func moveItem(_ itemID: UUID, into parentID: UUID, at index: Int? = nil) {
        confirmingProfileChange(of: [itemID], into: parentID) { [self] in
            store.edit { $0.moveItem(itemID, into: parentID, at: index) }
            showSpace(droppedIn: parentID)
        }
    }

    func moveItems(_ itemIDs: [UUID], into parentID: UUID, after anchorID: UUID?) {
        confirmingProfileChange(of: itemIDs, into: parentID) { [self] in
            store.edit { $0.moveItems(itemIDs, into: parentID, after: anchorID) }
            showSpace(droppedIn: parentID)
        }
    }

    private func showSpace(droppedIn parentID: UUID) {
        if library == nil, let space = state.space(containingItem: parentID) { selectSpace(space.id) }
    }

    private func confirmingProfileChange(of itemIDs: [UUID], into parentID: UUID, _ move: @escaping () -> Void) {
        let tabIDs = state.topLevelItemIDs(in: itemIDs).flatMap { id in
            state.tree.tab(id) != nil ? [id] : state.tree.tabs(under: id).map(\.id)
        }
        guard let space = state.space(containingItem: parentID), let first = tabIDs.first,
            let profileID = profile(containing: first)?.id, profileID != space.profileID
        else { return move() }
        ProfileDialogUtils.confirmMove(tabCount: tabIDs.count, to: space.name, in: self) { [self] in
            for window in store.windows { window.dropPages(of: tabIDs) }
            move()
            if library == nil, let last = tabIDs.last { select(last) }
        }
    }

    func deleteFolder(_ id: UUID) {
        guard let closed = state.closedFolder(id) else { return }
        multiSelection = SidebarMultiSelection()
        let tabIDs = state.tree.tabs(under: id).map(\.id)
        if tabIDs.isEmpty {
            store.edit { $0.removeFolder(id) }
            undoManager?.registerUndos([.restoreFolder(closed)], UndoStrings.deleteFolder)
            present(.undo("Folder deleted"), at: .window)
            return
        }
        closeTogether(tabIDs.reversed(), undoPrompt: UndoStrings.deleteFolder, completionToast: nil, folder: closed)
    }

    func moveSpace(_ spaceID: UUID, to index: Int) {
        guard let current = state.spaces.firstIndex(where: { $0.id == spaceID }), current != index else { return }
        store.edit { $0.moveSpace(spaceID, to: index) }
    }

    func renameSpace(_ spaceID: UUID, to name: String) {
        store.edit { $0.renameSpace(spaceID, to: name) }
    }

    func setSpaceIcon(_ icon: String?, for spaceID: UUID) {
        guard let space = state.space(spaceID), space.icon != icon else { return }
        store.edit { $0.setSpaceIcon(icon, for: spaceID) }
    }

    func theme(of space: SidebarSpace) -> WindowTheme { customTheme(of: space) ?? .default }

    func customTheme(of space: SidebarSpace) -> WindowTheme? {
        guard let presentation = spaceStyleEditor, presentation.spaceID == space.id else {
            return space.customInfo?.windowTheme
        }
        return presentation.editor.theme
    }

    func presentSpaceStyleEditor(for spaceID: UUID, from origin: WindowSpaceStyleEditorPresentation.Origin) {
        guard let space = state.space(spaceID) else { return }
        dismissSpaceStyleEditor()
        if origin == .sidebar { selectSpace(spaceID) }
        spaceStyleEditor = WindowSpaceStyleEditorPresentation(
            spaceID: spaceID, origin: origin, editor: SpaceStyleEditor(theme: space.customInfo?.windowTheme))
    }

    func updateSpaceStyleEditor(_ change: (inout SpaceStyleEditor) -> SpaceStyleEditor.State?) {
        guard var presentation = spaceStyleEditor else { return }
        let old = change(&presentation.editor)
        spaceStyleEditor = presentation
        if let old { registerThemeUndo(presentation.editor.theme(for: old), for: presentation.spaceID) }
    }

    func dismissSpaceStyleEditor() {
        guard let presentation = spaceStyleEditor else { return }
        spaceStyleEditor = nil
        let theme = presentation.editor.theme
        if theme != presentation.editor.originalTheme { setSpaceTheme(theme, for: presentation.spaceID) }
    }

    private func setSpaceTheme(_ theme: WindowTheme?, for spaceID: UUID) {
        guard state.space(spaceID) != nil else { return }
        store.edit { $0.setSpaceTheme(theme, for: spaceID) }
    }

    private func registerThemeUndo(_ theme: WindowTheme?, for spaceID: UUID) {
        undoManager?.registerUndos([.updateSpaceTheme(spaceID: spaceID, theme: theme)], UndoStrings.updateTheme)
    }

    func createProfile(named name: String) async -> UUID? {
        guard let profileID = await engine.createBrowserContext(userVisibleName: name) else { return nil }
        SiteSearchMigrations.seed(engine.browserContext(id: profileID))
        store.edit { $0.addProfile(profileID) }
        store.didCreateProfile(profileID)
        return profileID
    }

    func setProfile(_ profileID: UUID, forSpaces spaceIDs: [UUID]) {
        let spaceIDs = spaceIDs.filter { state.space($0).map { $0.profileID != profileID } ?? false }
        let tabIDs = spaceIDs.flatMap { state.tabs(in: $0).map(\.id) }
        for window in store.windows { window.dropPages(of: tabIDs) }
        store.edit { $0.setProfile(profileID, forSpaces: spaceIDs) }
        for window in store.windows.filter({ $0 !== self }) + [self] where spaceIDs.contains(window.selectedSpaceID) {
            window.refreshLiveFolders()
            window.closeCommandBar()
            window.selectedTabIDs[window.selectedSpaceID] = nil
            if let bottom = state.tabs(in: window.selectedSpaceID, pinned: false).last { window.select(bottom.id) }
        }
    }

    func setLittleProfile(_ profileID: UUID) {
        guard let little, let space, little.profile != profileID, state.profile(profileID) != nil else { return }
        endCommandBar()
        self.little?.profile = profileID
        store.edit { $0.setProfile(profileID, forSpaces: [space.id]) }
        ensureBrowser(for: profileID)
        if let tabID = selectedTabID { dropPages(of: [tabID]) }
        loadExtensions()
        ensurePresentedPages()
        if let url = little.session.entryPoint.url { LittleBrowserPreferences.setPreferredProfile(profileID, for: url) }
    }

    func archiveLittlePages() {
        guard isLittle else { return }
        for tab in state.tabs(in: selectedSpaceID) {
            end(tab.id, reason: .auto, closedBy: .auto) { page, _ in page.drop() }
        }
    }

    private func littlePageMoved(losing lost: [UUID], in destination: WindowModel) {
        afterClose = { [weak destination] in destination?.endLittlePages(lost) }
        window?.close()
    }

    private func endLittlePages(_ tabIDs: [UUID]) {
        for tabID in tabIDs { end(tabID, reason: .manual, closedBy: nil) { page, _ in page.drop() } }
    }

    func forgetProfile(_ id: UUID) {
        if let profile = state.profile(id) { dropPages(of: state.tree.tabs(under: profile.favoritesRootID).map(\.id)) }
        runtime.endOwner(of: windowID, in: contextID(id))
        autocompletes[id] = nil
    }

    private func dropPages(of tabIDs: [UUID]) {
        for tabID in tabIDs {
            if let peek = peeks[tabID] {
                dialogs[peek.id] = nil
                permissionRequests[peek.id] = nil
                discard(peek)
            }
            placeholders[tabID] = nil
            release(tabID)?.drop()
        }
    }

    func deleteSpace(_ spaceID: UUID) {
        guard state.spaces.count > 1, state.space(spaceID) != nil, store.deletingSpaces[spaceID] == nil else { return }
        let tabIDs = state.tabs(in: spaceID).map(\.id)
        for window in store.windows {
            for tabID in tabIDs {
                guard let peek = window.peeks[tabID] else { continue }
                window.dialogs[peek.id] = nil
                window.permissionRequests[peek.id] = nil
                window.discard(peek)
            }
        }
        let live = store.windows.flatMap { window in tabIDs.compactMap { window.pages[$0] } }
        guard !live.isEmpty else { return removeSpace(spaceID) }
        store.deletingSpaces[spaceID] = ClosingSpace(id: spaceID, window: self, closing: Set(live.map(\.id)))
        let group = UUID()
        runtime.gather(group) {
            for page in live { runtime.requestClose(PageID(page.id), in: group) }
        }
    }

    private func removeSpace(_ spaceID: UUID) {
        guard let closed = state.closedSpace(spaceID, wasFocused: selectedSpaceID == spaceID) else { return }
        let spaces = state.spaces
        if selectedSpaceID == spaceID { selectSpace(spaces[closed.index == 0 ? 1 : closed.index - 1].id) }
        store.edit { $0.removeSpace(spaceID) }
        undoManager?.registerUndos([.undoDeleteSpace(closed)], UndoStrings.deleteSpace)
        present(.undo("Space deleted"), at: .window)
    }

    func turnSpaceIntoFolder(_ spaceID: UUID, in destinationID: UUID) {
        guard let space = state.space(spaceID), let destination = state.space(destinationID),
            store.deletingSpaces[spaceID] == nil
        else { return }
        let tabIDs = state.tabs(in: spaceID).map(\.id)
        let crossesProfile = space.profileID != destination.profileID && !tabIDs.isEmpty
        let turn = { [self] in
            let focused = presentedTabIDs.contains(where: tabIDs.contains) ? selectedTabID : nil
            if crossesProfile { for window in store.windows { window.dropPages(of: tabIDs) } }
            var turned: SpaceTurnedIntoFolder?
            store.edit { turned = $0.turnSpaceIntoFolder(spaceID, in: destinationID) }
            guard let turned else { return }
            multiSelection = SidebarMultiSelection()
            selectedTabIDs[spaceID] = nil
            selectSpace(destinationID)
            if let focused { select(focused) }
            undoManager?.registerUndos([.undoTurnSpaceIntoFolder(turned)], UndoStrings.turnIntoFolder)
            present(.undo("Space turned into folder"), at: .window)
        }
        if crossesProfile {
            ProfileDialogUtils.confirmMove(tabCount: tabIDs.count, to: destination.name, in: self, proceed: turn)
        } else {
            turn()
        }
    }

    func togglePin() {
        guard let tabID = selectedTabID else { return }
        store.edit { $0.togglePin(tabID) }
    }

    func dismissFavoritesHint(for profileID: UUID) {
        store.edit { state in
            guard let index = state.profiles.firstIndex(where: { $0.id == profileID }) else { return }
            state.profiles[index].dismissedFavoritesHint = true
        }
    }

    func toggleFavorite() {
        guard let tabID = selectedTabID else { return }
        if state.isFavorite(tabID) { unfavorite(tabID) } else { favorite(tabID, at: nil) }
    }

    func unfavorite(_ tabID: UUID) {
        store.edit { $0.unfavoriteTab(tabID, in: selectedSpaceID) }
    }

    func favorite(_ tabIDs: [UUID], at index: Int) {
        guard let space else { return }
        var seen = Set<UUID>()
        let itemIDs = tabIDs.map { state.splitViewID(containing: $0) ?? $0 }.filter { seen.insert($0).inserted }
        confirmingProfileChange(of: itemIDs, into: space.unpinnedRootID) { [store] in
            store.edit { state in
                for (offset, tabID) in tabIDs.enumerated() {
                    state.favoriteTab(tabID, at: index + offset, in: space.profileID)
                }
            }
        }
    }

    func favorite(_ tabID: UUID, at index: Int?) {
        store.edit { $0.favoriteTab(tabID, at: index) }
    }

    func removeFavorite(_ tabID: UUID, group: ClosedGroup? = nil) {
        guard state.isFavorite(tabID) else { return }
        guard let page = holder(of: tabID)?.pages[tabID] else {
            for window in store.windows { window.placeholders[tabID] = nil }
            return archive(tabID, reason: .manual, closedBy: .window(id, group: group), sessionID: nil)
        }
        requestClose(page, as: .window(id, group: group))
    }

    func setSidebarMode(_ mode: SidebarMode) {
        guard mode != sidebarMode else { return }
        sidebarMode = mode
        store.sidebarViewPreferences.sidebarMode = mode
    }

    func setSidebarWidth(_ width: CGFloat) {
        guard width != sidebarWidth else { return }
        sidebarWidth = width
        store.sidebarViewPreferences.sidebarWidth = width
    }

    var showingArchive: Bool { library == .archive }
    var showingDownloads: Bool { library == .downloads }

    func viewLibrary(_ section: LibrarySection? = nil) {
        library = section.flatMap { librarySections.contains($0) ? $0 : nil } ?? lastLibrarySection
    }

    func exitLibrary() {
        library = nil
    }

    func restoreArchived(_ id: UUID) {
        guard let entry = state.archive.first(where: { $0.id == id }) else { return }
        let origin = entry.spaceID.flatMap { state.isGlobal($0) || $0 == selectedSpaceID ? $0 : nil } ?? selectedSpaceID
        let spaceID = store.routedSpace(for: entry.url, from: selectedSpaceID) ?? origin
        if let profileID = state.profile(containing: id)?.id, profileID != state.space(spaceID)?.profileID {
            let tabIDs = state.splitViewID(containing: id).map { state.tree.tabs(under: $0).map(\.id) } ?? [id]
            for window in store.windows { window.dropPages(of: tabIDs) }
        }
        store.edit { $0.restoreArchived(id, in: spaceID) }
        guard let space = state.space(containing: id) else { return }
        createdDates[id] = .now
        if !hasPage(for: id) { ensurePage(id) }
        present(.tabUnarchived(id, location: space.name), at: .window)
    }

    func viewRestored(_ id: UUID) {
        guard let spaceID = state.space(containing: id)?.id else { return }
        dismissToast()
        exitLibrary()
        selectSpace(spaceID)
        select(id)
    }

    func peekArchived(_ entryID: UUID) {
        guard let entry = state.archive.first(where: { $0.id == entryID }), let url = entry.url,
            let profileID = (entry.spaceID.flatMap { state.space($0) } ?? space)?.profileID
        else { return }
        closeArchivePeek()
        archivePeekID = entryID
        let context = context(for: profileID)
        Task { [weak self, id] in
            guard let page = await context.makePage(windowID: id, restoring: nil)?.page, let self else { return }
            guard showingArchive, archivePeekID == entryID else { return page.drop() }
            guard bindPeek(page, at: entryID, in: profileID) else { return }
            presentPeek(page, openedBy: nil)
            page.startObservingThumbnails()
            page.load(url)
        }
    }

    func expandPeek() {
        guard let ownerID = peekOwnerID, let page = peeks[ownerID] else { return }
        guard ownerID != archivePeekID else { return expandArchivePeek(page, entryID: ownerID) }
        let spaceID = store.routedSpace(for: page.url, from: selectedSpaceID) ?? selectedSpaceID
        guard state.space(spaceID)?.profileID == profile(containing: ownerID)?.id else {
            discardPeekPage(page)
            if let url = page.url { openRoutedLink(url, in: spaceID) }
            return
        }
        let besideOpener = spaceID == selectedSpaceID
        let tab = makeTab(url: page.url, title: page.title, opener: besideOpener ? ownerID : nil, peekOwner: ownerID)
        store.edit {
            if besideOpener { $0.openTab(tab, from: ownerID, in: spaceID) } else { $0.insertTab(tab, atTopOf: spaceID) }
        }
        createdDates[tab.id] = .now
        reinstall(page, for: tab.id)
        if !besideOpener { selectSpace(spaceID) }
        select(tab.id)
    }

    private func expandArchivePeek(_ page: any Page, entryID: UUID) {
        archivePeekID = nil
        if let spaceID = state.space(containing: entryID)?.id {
            discardPeekPage(page)
            selectSpace(spaceID)
            return select(entryID)
        }
        let tab = SidebarTab(id: entryID, title: page.title, url: page.url, viewedAt: .now)
        store.edit {
            $0.removeArchived(entryID)
            $0.insertTab(tab, atTopOf: selectedSpaceID)
        }
        createdDates[tab.id] = .now
        reinstall(page, for: tab.id)
        select(tab.id)
    }

    private func discardPeekPage(_ page: any Page) {
        dialogs[page.id] = nil
        permissionRequests[page.id] = nil
        extensionRequests[page.id] = nil
        discard(page)
    }

    private func discard(_ page: any Page) {
        runtime.unbind(PageID(page.id))
        page.drop()
    }

    var canAddPeekToSplitView: Bool {
        peek != nil && !showingArchive
            && selectedTabID.map { state.canAddSplitViewPane(beside: $0, in: selectedSpaceID) } ?? false
    }

    func addPeekToSplitView() {
        guard canAddPeekToSplitView, let ownerID = peekOwnerID, let page = peeks[ownerID] else { return }
        let tab = makeTab(url: page.url, title: page.title, opener: ownerID, peekOwner: ownerID)
        let spaceID = selectedSpaceID
        editSplitView(taking: [ownerID]) {
            $0.openTab(tab, from: ownerID, in: spaceID)
            let index = $0.presentedTabIDs(with: ownerID).firstIndex(of: ownerID).map { $0 + 1 }
            $0.openInSplitView(tab.id, beside: ownerID, in: spaceID, at: index)
        }
        createdDates[tab.id] = .now
        reinstall(page, for: tab.id)
        select(tab.id)
    }

    func closePeek() {
        guard let page = peek, let ownerID = peekOwnerID else { return }
        let inArchive = ownerID == archivePeekID
        peekTransition.dismiss(page.id, to: peekDismissalSource(to: inArchive ? nil : pages[ownerID])) { [weak self] in
            if self?.peeks[ownerID]?.id == page.id { self?.close(peek: page, inArchive: inArchive) }
        }
    }

    func closePeekAtOnce() {
        guard let page = peek else { return }
        close(peek: page, inArchive: peekOwnerID == archivePeekID)
    }

    private func close(peek page: any Page, inArchive: Bool) {
        if peekAwaitingDismissal?.pageID == page.id { endPeekDismissConfirmation() }
        guard runtime.requestClose(PageID(page.id)) else { return }
        if !inArchive { store.closing[page.id] = .window(id) }
    }

    private func escapeKeyPressed(consumedKeyDown: Bool, by pageID: UUID) {
        if let front = frontPage, front.isLoading { return front.stopLoading() }
        var prefersConfirmation = consumedKeyDown || page(id: pageID)?.isTextFieldActive == true
        switch keyBindings.state.bindings["exit"].flatMap({ $0.shortcut == nil ? nil : $0.priority }) {
        case nil, .low?: prefersConfirmation = true
        case .overrideWebView?: prefersConfirmation = false
        case .promptAfterConsumedByWebView?: break
        }
        guard let peek, peek.id == pageID else { return }
        guard prefersConfirmation, peekAwaitingDismissal?.pageID != pageID else { return closePeek() }
        endPeekDismissConfirmation()
        let wait = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1), tolerance: .zero)
            if !Task.isCancelled, self?.peekAwaitingDismissal?.pageID == pageID { self?.peekAwaitingDismissal = nil }
        }
        peekAwaitingDismissal = (pageID, wait)
    }

    private func endPeekDismissConfirmation() {
        peekAwaitingDismissal?.wait.cancel()
        peekAwaitingDismissal = nil
    }

    func restoreLastClosed() {
        if let tabID = reopenableTabID {
            reopenableTabID = nil
            return show(tabID)
        }
        guard let index = closedGroups.lastIndex(where: { !$0.steps.isEmpty }),
            let closed = closedGroups[index].removeLast()
        else { return }
        let group = closedGroups[index]
        if group.steps.isEmpty {
            closedGroups.remove(at: index)
            undoManager?.removeUndos(group.id.uuidString)
        }
        reopen(closed.steps, of: group, selecting: closed.selectedID)
    }

    private func reopen(_ steps: [ClosedPage], of group: ClosedGroup, selecting selectedID: UUID?) {
        let missing = steps.filter { state.tree.tab($0.id) == nil }
        store.edit { state in
            for split in group.splitViews {
                let tabs = split.tabIDs.compactMap { id in missing.first { $0.id == id }?.reopenedTab }
                guard tabs.count == split.tabIDs.count else { continue }
                let present = state.tree[split.parentID]?.childIDs ?? []
                state.restoreSplitView(split, tabs: tabs, at: group.index(of: split.id, among: present) ?? split.index)
            }
            for step in missing.reversed() where state.tree.tab(step.id) == nil {
                guard case .tab(let parentID, let index) = step.place else { continue }
                let present = state.tree[parentID]?.childIDs ?? []
                state.reopenTab(
                    step.reopenedTab, in: parentID, at: group.index(of: step.id, among: present) ?? index,
                    else: selectedSpaceID)
            }
        }
        for step in missing where state.tree.tab(step.id) != nil { createdDates[step.id] = .now }
        if let selectedID, state.tree.tab(selectedID) != nil {
            if let spaceID = state.space(containing: selectedID)?.id { selectSpace(spaceID) }
            library = nil
            select(selectedID, restoring: missing.first { $0.id == selectedID }?.sessionID)
        }
        for step in steps.reversed() {
            if case .peek = step.place { reopenPeek(step) }
        }
    }

    func perform(_ action: UndoAction) {
        switch action {
        case .updateSpaceTheme(let spaceID, let theme):
            guard let space = state.space(spaceID) else { return }
            let editing = spaceStyleEditor?.spaceID == spaceID
            registerThemeUndo(
                editing ? spaceStyleEditor?.editor.theme : space.customInfo?.windowTheme, for: spaceID)
            setSpaceTheme(theme, for: spaceID)
            if editing { spaceStyleEditor?.editor = SpaceStyleEditor(theme: theme) }
        case .restoreFolder(let closed):
            store.edit { $0.restoreFolder(closed, tabs: [], fallbackSpaceID: selectedSpaceID) }
            undoManager?.registerUndos([.deleteFolder(closed.id)], UndoStrings.deleteFolder)
        case .deleteFolder(let folderID):
            deleteFolder(folderID)
        case .undoTurnSpaceIntoFolder(let turned):
            let tabIDs = state.tree.tabs(under: turned.folderID).map(\.id)
            let focused = presentedTabIDs.contains(where: tabIDs.contains) ? selectedTabID : nil
            let crossesProfile = state.space(containingItem: turned.folderID)?.profileID != turned.space.profileID
            store.edit { $0.undoTurnSpaceIntoFolder(turned) }
            guard state.space(turned.space.id) != nil else { return }
            if crossesProfile { for window in store.windows { window.dropPages(of: tabIDs) } }
            if focused != nil { selectedTabIDs[selectedSpaceID] = nil }
            selectSpace(turned.space.id)
            if let focused { select(focused) }
            undoManager?.registerUndos(
                [.turnSpaceIntoFolder(turned.space.id, destinationID: turned.destinationID)],
                UndoStrings.turnIntoFolder)
        case .turnSpaceIntoFolder(let spaceID, let destinationID):
            turnSpaceIntoFolder(spaceID, in: destinationID)
        case .moveItems(let places, let splits):
            func home(_ parentID: UUID) -> UUID {
                state.tree[parentID] == nil ? splits.first { $0.id == parentID }?.parentID ?? parentID : parentID
            }
            let places = places.filter { state.tree[$0.id] != nil && state.tree[home($0.parentID)] != nil }
            let back = places.compactMap { place in
                state.tree.location(of: place.id).map { (id: place.id, parentID: $0.parentID, index: $0.index) }
            }
            func tabIDs(_ id: UUID) -> [UUID] {
                state.tree.tab(id) != nil ? [id] : state.tree.tabs(under: id).map(\.id)
            }
            let crossing = places.filter {
                state.space(containingItem: $0.id)?.profileID
                    != state.space(containingItem: home($0.parentID))?.profileID
            }.flatMap { tabIDs($0.id) }
            let shown = selectedTabID.flatMap { id in places.contains { tabIDs($0.id).contains(id) } ? id : nil }
            for window in store.windows { window.dropPages(of: crossing) }
            store.edit { state in
                for split in splits { state.remakeSplitView(split) }
                for place in places.sorted(by: { $0.index < $1.index }) {
                    state.tree.move(place.id, into: place.parentID, at: place.index)
                }
            }
            if let shown, let space = state.space(containing: shown) {
                selectedTabIDs[selectedSpaceID] = nil
                selectSpace(space.id)
                select(shown)
            }
            undoManager?.registerUndos(
                [.moveItems(back, splits: splits)],
                back.count == 1 ? UndoStrings.moveItem : UndoStrings.moveItems)
        case .undoDeleteSpace(let closed):
            var profileMissing = false
            store.edit { state in
                state.restoreSpace(closed)
                guard state.profile(closed.space.profileID) == nil else { return }
                profileMissing = true
                state.setProfile(SidebarProfile.defaultID, forSpaces: [closed.space.id])
            }
            guard let space = state.space(closed.space.id) else { return }
            if profileMissing { DispatchQueue.main.async { MissingProfileAlert.show(for: [space.name]) } }
            if closed.wasFocused { selectSpace(closed.space.id) }
            undoManager?.registerUndos([.deleteSpace(closed.space.id)], UndoStrings.deleteSpace)
        case .deleteSpace(let spaceID):
            guard let space = state.space(spaceID) else { return }
            SpaceDeletion.confirm(space, in: self)
            guard state.space(spaceID) != nil else { return }
            let pending = UUID().uuidString
            undoManager?.registerUndos([.deleteSpace(spaceID)], UndoStrings.deleteSpace, pending)
            Task { [weak self] in self?.undoManager?.removeUndos(pending) }
        case .undoCloseItems(let groupID):
            guard let index = closedGroups.firstIndex(where: { $0.id == groupID }) else { return }
            let group = closedGroups.remove(at: index)
            if let folder = group.folder, state.tree[folder.id] == nil {
                let steps = Dictionary(group.steps.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                let tabs = group.steps.reversed().map(\.reopenedTab)
                store.edit { $0.restoreFolder(folder, tabs: tabs, fallbackSpaceID: selectedSpaceID) }
                for tab in tabs { createdDates[tab.id] = .now }
                expandedFolderIDs.insert(folder.id)
                if let focused = group.focusedTabID, let spaceID = state.space(containing: focused)?.id {
                    selectSpace(spaceID)
                    expandAncestors(of: focused)
                    select(focused, restoring: steps[focused]?.sessionID)
                }
                undoManager?.registerUndos([.deleteFolder(folder.id)], group.undoPrompt)
                return
            }
            reopen(group.steps, of: group, selecting: group.focusedTabID)
            if case .peek(let ownerID)? = group.steps.first?.place {
                undoManager?.registerUndos([.closePeek(ownerID: ownerID)], group.undoPrompt)
            } else {
                undoManager?.registerUndos(
                    [.closeItems(group.steps.map(\.id), undoPrompt: group.undoPrompt)], group.undoPrompt)
            }
        case .closeItems(let tabIDs, let undoPrompt):
            let tabIDs = tabIDs.filter { state.tree.tab($0) != nil }
            guard let first = tabIDs.first else { return }
            let group = ClosedGroup(
                undoPrompt: undoPrompt, splitViews: closedSplitViews(among: tabIDs), order: tabIDs,
                siblings: closedSiblings(of: tabIDs))
            push(group)
            if state.isFavorite(first) {
                removeFavorite(first, group: group)
            } else if state.isPinned(first) {
                archivePinned(first, group: group)
            } else {
                for tabID in tabIDs { close(tabID, group: group) }
            }
        case .closePeek(let ownerID):
            guard let page = peeks[ownerID] else { return }
            let group = ClosedGroup(undoPrompt: UndoStrings.closePeek)
            push(group)
            requestClose(page, as: .window(id, group: group))
        }
    }

    private func reopenPeek(_ closed: ClosedPage) {
        guard case .peek(let ownerID) = closed.place, let profile = profile(containing: ownerID) else { return }
        store.edit { $0.removeArchived(closed.id) }
        guard !store.windows.contains(where: { $0.peeks[ownerID] != nil }) else { return }
        if let spaceID = state.space(containing: ownerID)?.id { selectSpace(spaceID) }
        library = nil
        select(ownerID)
        let context = context(for: profile.id)
        ensureBrowser(for: profile.id)
        Task { [weak self, id] in
            guard let made = await context.makePage(windowID: id, restoring: closed.sessionID), let self else { return }
            guard state.tree.tab(ownerID) != nil, peeks[ownerID] == nil else { return made.page.drop() }
            peek(made.page, from: ownerID)
            if !made.restored, let url = closed.url { made.page.load(url) }
        }
    }

    func deleteArchived(_ id: UUID) {
        store.edit { $0.removeArchived(id) }
    }

    func clearArchive() {
        store.edit { $0.clearArchive() }
    }

    func close(_ tabID: UUID, reason: SidebarArchivedTab.Reason = .manual, group: ClosedGroup? = nil) {
        if let owner = store.windows.first(where: { $0.calendarSignIns[tabID] != nil }) {
            owner.calendarSignIns[tabID]?.schedule.cancelConnection()
            return owner.finishCalendarSignIn(tabID)
        }
        if state.isFavorite(tabID) {
            if let tab = state.tree.tab(tabID), let url = tab.url, let page = pages[tabID], !tab.isAt(page.url) {
                page.load(url)
            }
            return deselect(tabID)
        }
        let page = holder(of: tabID)?.pages[tabID]
        let request: CloseRequest = reason == .auto ? .auto : .window(id, group: group)
        guard let page, !state.isPinned(tabID) else {
            return end(tabID, reason: reason, closedBy: request, leavingPage: true) { page, _ in page.drop() }
        }
        requestClose(page, as: request)
    }

    private func requestClose(_ page: any Page, as request: CloseRequest) {
        guard runtime.requestClose(PageID(page.id), in: request.group?.id) else { return }
        store.closing[page.id] = request
    }

    func closeModalItemSwitcherItem(_ tabID: UUID) {
        guard state.isPinned(tabID) || state.isFavorite(tabID), state.splitViewID(containing: tabID) == nil else {
            return close(tabID)
        }
        modalItemSwitcher?.keptSnapshots[tabID] = state.tree.tab(tabID).flatMap(snapshot(for:))
        if !leavePage(of: tabID) {
            for window in store.windows {
                window.placeholders[tabID] = nil
                window.release(tabID)?.drop()
            }
        }
        deselectedTabIDs.insert(tabID)
        for (spaceID, selected) in selectedTabIDs where selected == tabID {
            show(nil, after: tabID, in: spaceID)
        }
    }

    func archivePinned(_ tabID: UUID, group: ClosedGroup? = nil) {
        guard state.isPinned(tabID) else { return close(tabID, group: group) }
        store.archivingPins.insert(tabID)
        guard let page = holder(of: tabID)?.pages[tabID] else {
            return end(tabID, reason: .manual, closedBy: .window(id, group: group)) { page, _ in page.drop() }
        }
        requestClose(page, as: .window(id, group: group))
    }

    var canClearTabs: Bool { !unpinnedTabs.isEmpty }

    func clearTabs(in spaceID: UUID? = nil) {
        let spaceID = spaceID ?? selectedSpaceID
        var tabIDs = state.tabs(in: spaceID, pinned: false).map(\.id)
        if !clearsAllTabs(in: spaceID) { tabIDs.removeAll(where: presentedTabIDs.contains) }
        closeTogether(tabIDs.sorted { lastActiveDates[$0] ?? .distantPast < lastActiveDates[$1] ?? .distantPast })
    }

    func clearsAllTabs(in spaceID: UUID) -> Bool {
        let rowIDs = state.entries(in: spaceID, pinned: false).map(\.id)
        let selectedID = selectedTabID.map { state.splitViewID(containing: $0) ?? $0 }
        return rowIDs.count == 1 || !(selectedID.map(rowIDs.contains) ?? false)
    }

    func archiveTabs(below tabID: UUID) {
        guard let space = state.space(containing: tabID) else { return }
        let tabIDs = state.tabs(in: space.id, pinned: false).map(\.id)
        guard let index = tabIDs.firstIndex(of: tabID) else { return }
        closeTogether(tabIDs[(index + 1)...].reversed())
    }

    func archiveTabs(above tabID: UUID) {
        guard let space = state.space(containing: tabID) else { return }
        let tabIDs = state.tabs(in: space.id, pinned: false).map(\.id)
        guard let index = tabIDs.firstIndex(of: tabID) else { return }
        closeTogether(tabIDs[..<index].reversed(), selectingInstead: tabID)
    }

    func archiveOtherTabs(keeping tabIDs: [UUID]) {
        guard let first = tabIDs.first, let space = state.space(containing: first) else { return }
        let others = state.tabs(in: space.id, pinned: false).map(\.id).filter { !tabIDs.contains($0) }
        closeTogether(others.reversed(), selectingInstead: first)
    }

    func hasOtherTabs(than tabIDs: [UUID]) -> Bool {
        guard let first = tabIDs.first, let space = state.space(containing: first) else { return false }
        return state.tabs(in: space.id, pinned: false).contains { !tabIDs.contains($0.id) }
    }

    func duplicate(_ tabID: UUID) {
        multiSelection = SidebarMultiSelection()
        let holder = holder(of: tabID)
        let page = holder?.pages[tabID]
        let left = state.tree.tab(tabID).flatMap { leftAddress($0, page: page) }.map { ($0, page?.title ?? "") }
        let spaceID = selectedSpaceID
        var copyID: UUID?
        store.edit { copyID = $0.duplicateTab(tabID, in: spaceID, leftAddress: left) }
        guard let copyID else { return }
        createdDates[copyID] = .now
        guard let holder, let clone = page?.duplicate() else { return ensurePage(copyID) }
        holder.install(clone, for: copyID)
    }

    func replacePinnedURLWithCurrent(_ tabID: UUID) {
        guard let page = livePage(for: tabID), let url = page.url else { return }
        store.edit { $0.setPinnedURL(tabID, to: url, title: page.title) }
        if let favicon = page.favicon { store.setSavedFavicon(tabID, favicon) }
    }

    func editPinnedURL(_ tabID: UUID, to url: URL) {
        store.edit { $0.setPinnedURL(tabID, to: url, title: "") }
        livePage(for: tabID)?.load(url)
    }

    func audio(of tabID: UUID) -> (isAudible: Bool, isMuted: Bool)? {
        livePage(for: tabID).map { ($0.isAudible, $0.isMuted) }
    }

    func toggleMuted(_ tabID: UUID) {
        guard let page = livePage(for: tabID) else { return }
        page.isMuted.toggle()
        let status: SidebarTab.MuteStatus = page.isMuted ? .mute : .allowAudio
        store.edit { $0.setMuteStatus(tabID, to: status) }
    }

    func toggleMuted(page pageID: UUID) {
        if let tabID = tabID(of: pageID) { toggleMuted(tabID) }
    }

    func toggleMuted(_ tabIDs: [UUID]) {
        let pages = tabIDs.compactMap(livePage(for:))
        let muted = pages.isEmpty || pages.contains { !$0.isMuted }
        for page in pages { page.isMuted = muted }
        store.edit { state in for tabID in tabIDs { state.setMuteStatus(tabID, to: muted ? .mute : .allowAudio) } }
    }

    func setTabIcon(_ tabID: UUID, to icon: String?) {
        store.edit { $0.setTabIcon(tabID, to: icon) }
    }

    func renameTab(_ tabID: UUID, to title: String) {
        store.edit { $0.renameTab(tabID, to: title) }
    }

    func renameSplitView(_ splitID: UUID, to title: String) {
        store.edit { $0.renameSplitView(splitID, to: title) }
    }

    func deselectSplitView() {
        selectedTabIDs[selectedSpaceID] = nil
    }

    func closeSplitViewPages(_ splitID: UUID) {
        let tabIDs = state.tree[splitID]?.childIDs ?? []
        guard let first = tabIDs.first, let spaceID = state.space(containing: first)?.id else { return }
        if tabIDs.contains(where: { selectedTabIDs[spaceID] == $0 }) { selectedTabIDs[spaceID] = nil }
        for tabID in tabIDs where store.windows.contains(where: { $0.pages[tabID] != nil }) { close(tabID) }
    }

    func closeSplitView(_ splitID: UUID) {
        guard state.splitView(splitID) != nil else { return }
        closeTogether(
            state.tree.tabs(under: splitID).map(\.id).reversed(), undoPrompt: UndoStrings.archiveTabs,
            completionToast: nil)
    }

    private func closedSplitViews(among tabIDs: [UUID]) -> [ClosedSplitView] {
        Set(tabIDs.compactMap(state.splitViewID(containing:))).compactMap { splitID in
            guard let data = state.splitView(splitID), let place = state.tree.location(of: splitID),
                let paneIDs = state.tree[splitID]?.childIDs, Set(paneIDs).isSubset(of: tabIDs)
            else { return nil }
            return ClosedSplitView(
                id: splitID, data: data, parentID: place.parentID, index: place.index, tabIDs: paneIDs,
                focusedTabID: focusedTabID(of: splitID))
        }
    }

    private func closedSiblings(of tabIDs: [UUID]) -> [UUID] {
        Set(tabIDs.compactMap(state.tree.rootID(of:))).flatMap { state.tree.descendants(of: $0).map(\.id) }
    }

    private func closeTogether(
        _ tabIDs: [UUID], undoPrompt: String? = nil, completionToast: CloseItemsCompletionToast? = .clearedTabs,
        folder: ClosedFolder? = nil, selectingInstead keptID: UUID? = nil
    ) {
        guard !tabIDs.isEmpty else { return }
        let closing = Set(tabIDs)
        let group = ClosedGroup(
            undoPrompt: undoPrompt ?? UndoStrings.clearTabs(tabIDs.count),
            focusedTabID: selectedTabID.flatMap { closing.contains($0) ? $0 : nil },
            completionToast: completionToast, splitViews: folder == nil ? closedSplitViews(among: tabIDs) : [],
            folder: folder, order: tabIDs, siblings: closedSiblings(of: tabIDs))
        if window?.undoManager?.isRedoing == true { push(group) }
        if let selected = selectedTabID, closing.contains(selected) {
            let next =
                keptID.flatMap { state.isSelectable($0, in: selectedSpaceID) ? $0 : nil }
                ?? nextSelection(closing: selected, deselecting: false, in: selectedSpaceID, alsoClosing: closing)
            show(next, after: nil, in: selectedSpaceID)
        }
        runtime.gather(group.id) {
            for tabID in tabIDs {
                if state.isPinned(tabID) { archivePinned(tabID, group: group) } else { close(tabID, group: group) }
            }
        }
    }

    func respond(to request: PagePermissionRequest, with response: PermissionResponse) {
        guard let pageID = permissionRequests.first(where: { $0.value.contains { $0 === request } })?.key else {
            return
        }
        answeredPermissionRequest = (pageID, request)
        request.respond(response)
    }

    func permissionPromptClosed() {
        guard let answered = answeredPermissionRequest else { return }
        answeredPermissionRequest = nil
        permissionRequests[answered.pageID]?.first { $0 !== answered.request }?.respond(.dismiss)
    }

    private func forget(_ request: PagePermissionRequest) {
        for (pageID, requests) in permissionRequests where requests.contains(where: { $0 === request }) {
            permissionRequests[pageID] = requests.filter { $0 !== request }
            if permissionRequests[pageID]?.isEmpty == true { permissionRequests[pageID] = nil }
        }
    }

    func forget(_ dialog: PageDialog) {
        for (pageID, shown) in dialogs where shown.contains(where: { $0 === dialog }) {
            dialogs[pageID] = shown.filter { $0 !== dialog }
            if dialogs[pageID]?.isEmpty == true { dialogs[pageID] = nil }
        }
    }

    func beginClose() {
        runtime.beginClose(windowID)
    }

    func cancelClose() {
        runtime.cancelClose(windowID)
        ensurePresentedPages()
    }

    func dropAll() {
        for (tabID, signIn) in calendarSignIns {
            signIn.schedule.cancelConnection()
            finishCalendarSignIn(tabID)
        }
        runtime.beginClose(windowID)
        focus.windowClosed()
        if sidebarContext == .global { archivePeeks() }
        dialogs = [:]
        permissionRequests = [:]
        extensionRequests = [:]
        openSaveDeclines.values.forEach { $0() }
        openSaveDeclines = [:]
        closeExtensionPopup()
        littleDownloads?.end()
        libraryModel.end()
        archivePeekID = nil
        queuedNavigations = [:]
        runtime.finishClose(windowID)
        runtimeChanged()
    }

    func archivePeeks() {
        for (ownerID, page) in peeks where ownerID != archivePeekID && state.tree.tab(ownerID) != nil {
            archivePeek(page, of: ownerID)
        }
    }

    private func archivePeek(_ page: any Page, of ownerID: UUID, saving: Bool = false) {
        guard sidebarContext != .incognito else { return }
        let spaceID = spaceID(ofPeekOwner: ownerID)
        if saving {
            store.edit { $0.archivePage(id: page.id, title: page.title, url: page.url, in: spaceID) }
        } else {
            store.archivePage(page, in: spaceID)
        }
    }

    @discardableResult
    func release(_ tabID: UUID) -> (any Page)? {
        if let key = key(for: tabID), runtime.isCreating(key, for: windowID) { runtime.cancelCreation(key) }
        forget(tabID)
        guard let page = pages[tabID] else { return nil }
        runtime.unbind(PageID(page.id))
        return page
    }

    private func forget(_ tabID: UUID) {
        queuedNavigations.removeValue(forKey: tabID)
        settledLiveTitles.removeValue(forKey: tabID)
    }

    func reconcile() {
        for (tabID, signIn) in calendarSignIns where state.tree.tab(tabID) == nil {
            calendarSignIns.removeValue(forKey: tabID)
            signIn.schedule.cancelConnection()
        }
        if space == nil, let first = spaces.first { selectedSpaceID = first.id }
        for (spaceID, tabID) in selectedTabIDs where !state.isSelectable(tabID, in: spaceID) {
            selectedTabIDs.removeValue(forKey: spaceID)
        }
        if let tabID = reopenableTabID, state.tree.tab(tabID) == nil { reopenableTabID = nil }
        for tabID in Array(pages.keys) where state.tree.tab(tabID) == nil { release(tabID)?.drop() }
        for (ownerID, page) in peeks where ownerID != archivePeekID && state.tree.tab(ownerID) == nil {
            runtime.unbind(PageID(page.id))
            archivePeek(page, of: ownerID)
            page.close()
        }
        for tabID in Array(placeholders.keys) where state.tree.tab(tabID) == nil { placeholders[tabID] = nil }
        for tabID in Array(lastActiveDates.keys) where state.tree.tab(tabID) == nil { lastActiveDates[tabID] = nil }
        for tabID in Array(createdDates.keys) where state.tree.tab(tabID) == nil { createdDates[tabID] = nil }
        if let previousTabID, state.tree.tab(previousTabID) == nil { self.previousTabID = nil }
        presentation.forget(
            where: { state.tree[$0.rawValue] != nil }, contents: { state.tree.tab($0.rawValue) != nil })
        expandedFolderIDs = expandedFolderIDs.filter { state.tree.folder($0) != nil }
        if let editingFolderID, state.tree.folder(editingFolderID) == nil { self.editingFolderID = nil }
        if renamingItemID != selectedRowID { renamingItemID = nil }
        presentationChanged(.records)
    }

    private func navigationPolicy(for tabID: UUID, to target: URL) -> NavigationPolicy {
        guard state.keepsAddress(tabID), state.splitViewID(containing: tabID) == nil,
            let saved = state.tree.tab(tabID)?.url
        else { return .navigate }
        if opensInAnotherApp(target) { return .navigate }
        let page = pages[tabID]
        if let page {
            updateURLLock(of: page, for: tabID)
            if case .unlockedForAuthenticationFlow = store.urlLocks[page.id]?.state { return .navigate }
        }
        let current = page?.committedURL ?? saved
        if target.host == current.host || target.host == saved.host { return .navigate }
        return target.isKnownAuthFlowURL(from: current) ? .navigate : .newPage
    }

    private func opensInAnotherApp(_ url: URL) -> Bool {
        guard let scheme = url.scheme, !["http", "https", "file"].contains(scheme) else { return false }
        return NSWorkspace.shared.urlForApplication(toOpen: url) != nil
    }

    private func updateURLLock(of page: any Page, for tabID: UUID) {
        let tab = state.tree.tab(tabID)
        let seen = store.urlLocks[page.id] ?? (tab?.url, .intrinsic)
        guard let url = page.committedURL, seen.url != url else { return }
        let saved = state.keepsAddress(tabID) ? tab?.url : nil
        store.urlLocks[page.id] = (url, seen.state.updated(from: seen.url, to: url, savedURL: saved))
    }

    private func shows(_ tabID: UUID) -> Bool {
        presentedTabIDs.contains(tabID) && pages[tabID] == nil
    }

    private func spaceID(ofPeekOwner ownerID: UUID) -> UUID? {
        if state.tree.tab(ownerID) != nil { return state.space(containing: ownerID)?.id }
        if let entry = state.archive.last(where: { $0.id == ownerID }) { return entry.spaceID }
        return selectedSpaceID
    }

    private func closeArchivePeek() {
        guard let entryID = archivePeekID, let page = peeks[entryID] else { return }
        archivePeekID = nil
        runtime.requestClose(PageID(page.id))
    }

    private func end(
        _ tabID: UUID, reason: SidebarArchivedTab.Reason, closedBy request: CloseRequest?,
        sessionID: PageSessionID? = nil, leavingPage: Bool = false, _ finish: (any Page, Bool) -> Void
    ) {
        guard let spaceID = state.space(containing: tabID)?.id else { return }
        let pinned = state.isPinned(tabID)
        let wasSelected = selectedTabIDs[spaceID] == tabID
        let deselecting = pinned && !store.archivingPins.contains(tabID)
        let referrer = referrerSelections.removeValue(forKey: tabID)
        let next =
            wasSelected && request?.group == nil
            ? referrer.flatMap { state.isSelectable($0, in: spaceID) ? $0 : nil }
                ?? nextSelection(closing: tabID, deselecting: deselecting, in: spaceID) : nil
        let left = leavingPage && deselecting && leavePage(of: tabID)
        let page = left ? nil : store.windows.compactMap { $0.release(tabID) }.first
        for window in store.windows {
            if !left { window.placeholders[tabID] = nil }
            window.createdDates[tabID] = nil
        }
        let closesWindow =
            (sidebarContext == .standalone || isLittle)
            && state.tabs(in: spaceID).map(\.id) == [tabID]
        if closesWindow, sidebarContext == .standalone {
            store.edit { $0.removeTab(tabID) }
        } else if !pinned || store.archivingPins.remove(tabID) != nil {
            archive(tabID, reason: reason, closedBy: request, sessionID: sessionID)
        }
        if let page { finish(page, pinned) }
        if closesWindow { Task { [weak window] in window?.close() } }
        if deselecting { deselectedTabIDs.insert(tabID) }
        if deselecting, wasSelected, spaceID == selectedSpaceID { reopenableTabID = tabID }
        if wasSelected { show(next, after: deselecting ? tabID : nil, in: spaceID) }
        if wasSelected, let referrer, referrer != next { show(referrer) }
        if !deselecting { for window in store.windows { window.updateModalItemSwitcher(closing: tabID) } }
    }

    private func archive(
        _ tabID: UUID, reason: SidebarArchivedTab.Reason, closedBy request: CloseRequest?, sessionID: PageSessionID?
    ) {
        let closed = state.tree.tab(tabID).flatMap { tab in
            state.tree.location(of: tabID).map {
                ClosedPage(
                    id: tabID, title: tab.title, url: tab.url, place: .tab(parentID: $0.parentID, index: $0.index),
                    sessionID: sessionID, tab: tab)
            }
        }
        let requester = store.windows.first { $0.id == request?.windowID }
        let focused = requester?.selectedTabID == tabID
        if sidebarContext == .incognito {
            store.edit { $0.removeTab(tabID) }
        } else {
            store.edit { $0.archiveTab(tabID, reason: reason) }
        }
        if let closed, requester?.isLittle != true {
            requester?.remember(
                closed,
                in: request?.group
                    ?? ClosedGroup(undoPrompt: UndoStrings.archiveTab, focusedTabID: focused ? tabID : nil))
        }
        if let folder = request?.group?.folder, state.tree.folder(folder.id) != nil,
            state.tree.tabs(under: folder.id).isEmpty,
            Set(state.tree.descendants(of: folder.id).map(\.id)).isSubset(
                of: Set(folder.descendants.compactMap { $0.folder?.id }))
        {
            store.edit { $0.removeFolder(folder.id) }
            requester?.present(.undo("Folder deleted"), at: .window)
        }
    }

    private func remember(_ closed: ClosedPage, in group: ClosedGroup) {
        if let index = closedGroups.firstIndex(of: group) { return closedGroups[index].add(closed) }
        var group = group
        group.add(closed)
        push(group)
    }

    private func push(_ group: ClosedGroup) {
        closedGroups.append(group)
        if closedGroups.count > 10 { closedGroups.removeFirst() }
        undoManager?.registerUndos([.undoCloseItems(groupID: group.id)], group.undoPrompt, group.id.uuidString)
        if group.completionToast == .clearedTabs { present(.undo("Cleared Tabs"), at: .window) }
    }

    private func deselect(_ tabID: UUID) {
        guard selectedTabID == tabID else { return }
        deselectedTabIDs.insert(tabID)
        reopenableTabID = tabID
        show(nextSelection(closing: tabID, deselecting: true, in: selectedSpaceID), after: tabID, in: selectedSpaceID)
    }

    private func nextSelection(
        closing tabID: UUID, deselecting: Bool, in spaceID: UUID, alsoClosing others: Set<UUID> = []
    ) -> UUID? {
        let panes = state.presentedTabIDs(with: tabID).filter { $0 == tabID || !others.contains($0) }
        if panes.count > 1, let index = panes.firstIndex(of: tabID) {
            return panes[index + 1 < panes.count ? index + 1 : index - 1]
        }
        let excluded = others.union(deselectedTabIDs)
        if !deselecting, let opened = openerSelection(closing: tabID, in: spaceID, excluding: excluded) {
            return opened
        }
        if let previousTabID, previousTabID != tabID, !excluded.contains(previousTabID),
            state.isSelectable(previousTabID, in: spaceID)
        {
            return previousTabID
        }
        guard !deselecting else { return nil }
        let staying = { (tab: SidebarTab) in tab.id != tabID && !excluded.contains(tab.id) }
        let today = state.tabs(in: spaceID, pinned: false)
        if let index = today.firstIndex(where: { $0.id == tabID }),
            let neighbour = today[..<index].last(where: staying) ?? today[(index + 1)...].first(where: staying)
        {
            return neighbour.id
        }
        let active = state.selectableTabs(in: spaceID).compactMap { tab in
            lastActiveDates[tab.id].flatMap { staying(tab) && pages[tab.id] != nil ? (tab.id, $0) : nil }
        }
        return active.max { $0.1 < $1.1 }?.0
    }

    private func openerSelection(closing tabID: UUID, in spaceID: UUID, excluding excluded: Set<UUID>) -> UUID? {
        guard let tab = state.tree.tab(tabID) else { return nil }
        let today = state.tabs(in: spaceID, pinned: false).filter { $0.id == tabID || !excluded.contains($0.id) }
        let index = today.firstIndex { $0.id == tabID }
        if let index {
            let neighbours = [index - 1, index + 1].filter(today.indices.contains).map { today[$0] }
            if let child = neighbours.first(where: { $0.openerID == tabID }) { return child.id }
        }
        if openerPool.contains(tabID), let index, let openerID = tab.openerID,
            let sibling = today[(index + 1)...].first(where: { $0.openerID == openerID && openerPool.contains($0.id) })
        {
            return sibling.id
        }
        guard let before = tab.activeTabBeforeCreationID, !excluded.contains(before), openerPool.contains(before),
            state.isSelectable(before, in: spaceID),
            state.isFavorite(before) || state.space(containing: before)?.id == selectedSpaceID
        else { return nil }
        return before
    }

    private func hasPage(for tabID: UUID) -> Bool {
        key(for: tabID).map { runtime.index.contents[$0] != nil } ?? false
    }

    private func ensurePage(_ tabID: UUID, restoring sessionID: PageSessionID? = nil) {
        guard let key = key(for: tabID) else { return }
        runtime.ensure(key, for: windowID, restoring: sessionID.map { ClosedPageSessionID(rawValue: $0.rawValue) })
    }

    private func leavePage(of tabID: UUID) -> Bool {
        guard store.windows.contains(where: { $0 !== self && $0.presentedTabIDs.contains(tabID) }) else { return false }
        placeholders[tabID] = nil
        handOff(tabID)
        return true
    }

    private func handOff(_ tabID: UUID) {
        guard let key = key(for: tabID), let heir = store.windows.first(where: { $0 !== self && $0.shows(tabID) })
        else { return }
        runtime.ensure(key, for: heir.windowID, keepingFrame: false)
    }

    private func takePage(of tabID: UUID, from holder: WindowModel) {
        guard let key = holder.key(for: tabID) else { return }
        runtime.ensure(key, for: windowID, keepingFrame: false)
    }

    private func takeRequests(of page: any Page, from holder: WindowModel) {
        if let moved = holder.dialogs.removeValue(forKey: page.id) { dialogs[page.id] = moved }
        if let moved = holder.permissionRequests.removeValue(forKey: page.id) { permissionRequests[page.id] = moved }
        if let moved = holder.extensionRequests.removeValue(forKey: page.id) { extensionRequests[page.id] = moved }
    }

    private func keepFrame(of page: any Page, for tabID: UUID) {
        guard presentedTabIDs.contains(tabID) else { return }
        page.snapshot { [weak self] image in
            Task { @MainActor [weak self] in
                guard let self, shows(tabID) else { return }
                if let image { placeholders[tabID] = image } else { keepFrameLater(of: page, for: tabID) }
            }
        }
    }

    private func keepFrameLater(of page: any Page, for tabID: UUID, attempts: Int = 2) {
        guard attempts > 0, placeholders[tabID] == nil, shows(tabID) else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, placeholders[tabID] == nil, shows(tabID) else { return }
            page.snapshot { [weak self] image in
                guard let self, shows(tabID) else { return }
                if let image {
                    placeholders[tabID] = image
                } else {
                    keepFrameLater(of: page, for: tabID, attempts: attempts - 1)
                }
            }
        }
    }

    @discardableResult
    private func install(_ page: any Page, for tabID: UUID) -> Bool {
        guard let profileID = profile(containing: tabID)?.id ?? shownProfileID,
            runtime.bind(EnginePage(page), as: .content(ContentID(tabID)), in: contextID(profileID), to: windowID)
        else {
            page.drop()
            return false
        }
        installed(page, for: tabID)
        return true
    }

    private func reinstall(_ page: any Page, for tabID: UUID) {
        guard runtime.rebind(PageID(page.id), as: .content(ContentID(tabID))) else { return }
        installed(page, for: tabID)
    }

    private func installed(_ page: any Page, for tabID: UUID) {
        if let profile = profile(containing: tabID) { ensureBrowser(for: profile.id) }
        save(page, for: tabID)
        observe(page, for: tabID)
    }

    @discardableResult
    private func bindPeek(_ page: any Page, at ownerID: UUID, in profileID: UUID?) -> Bool {
        guard let profileID = profileID ?? shownProfileID,
            runtime.bind(EnginePage(page), as: .peek(PeekAnchor(ownerID)), in: contextID(profileID), to: windowID)
        else {
            page.drop()
            return false
        }
        return true
    }

    func runtimeChanged() {
        var held: [UUID: any Page] = [:]
        var previews: [UUID: any Page] = [:]
        var opened: [UUID: any Browser] = [:]
        for owner in runtime.owners(of: windowID) {
            for (content, page) in owner.contents { held[content.rawValue] = page.page }
            for (anchor, page) in owner.peeks { previews[anchor.rawValue] = page.page }
            if let browser = owner.browser { opened[owner.context.profile.rawValue] = browser }
        }
        if pages.mapValues(ObjectIdentifier.init) != held.mapValues(ObjectIdentifier.init) { pages = held }
        if peeks.mapValues(ObjectIdentifier.init) != previews.mapValues(ObjectIdentifier.init) { peeks = previews }
        if browsers.mapValues(ObjectIdentifier.init) != opened.mapValues(ObjectIdentifier.init) { browsers = opened }
    }

    func claim(for context: ContextID) -> CreatedBrowser.ID? {
        guard let claimed = claimedBrowser, claimed.profileID == context.profile.rawValue else { return nil }
        claimedBrowser = nil
        return claimed.id
    }

    func received(_ event: BrowserEvent, in context: ContextID) {
        switch event {
        case .opened(let page, let isActive): place(page, isActive: isActive, in: context.profile.rawValue)
        case .restoredPages(let pages): receive(pages, in: context.profile.rawValue)
        }
    }

    func wants(_ content: ContentID, in context: ContextID) -> Bool {
        guard state.tree.tab(content.rawValue) != nil, let profile = profile(containing: content.rawValue) else {
            return false
        }
        return contextID(profile.id) == context
    }

    func presents(_ content: ContentID) -> Bool { presentedTabIDs.contains(content.rawValue) }

    func created(_ page: EnginePage, for content: ContentID, restored: Bool, requesters: [WindowID]) {
        let tabID = content.rawValue
        guard let tab = state.tree.tab(tabID) else { return }
        if let context = key(for: tabID)?.context { store.restoreMatcher?.fallback(content, in: context) }
        if tab.muteStatus == .mute { page.page.isMuted = true }
        installed(page.page, for: tabID)
        let waiting = requesters.compactMap { id in store.windows.first { $0.windowID == id } }
        let queued = waiting.compactMap { $0.queuedNavigations.removeValue(forKey: tabID) }.first
        if let url = queued?.url ?? (restored ? nil : tab.url) { page.page.load(url) }
    }

    func received(_ event: PageEvent, from page: EnginePage, as role: PageRole) {
        handle(event, for: page.page.id)
    }

    func willGive(_ page: EnginePage, as role: PageRole) {
        if let content = role.content { keepFrame(of: page.page, for: content.rawValue) }
    }

    func took(_ page: EnginePage, as role: PageRole, from source: WindowID) {
        let holder = store.windows.first { $0.windowID == source }
        if let holder { takeRequests(of: page.page, from: holder) }
        guard let tabID = role.content?.rawValue else { return }
        holder?.forget(tabID)
        placeholders[tabID] = nil
        installed(page.page, for: tabID)
        if let queued = dequeueNavigation(for: tabID), queued.wait == .handoff { page.page.load(queued.url) }
    }

    func missed(_ page: EnginePage, for content: ContentID) {
        queuedNavigations[content.rawValue] = nil
        keepFrameLater(of: page.page, for: content.rawValue)
    }

    func membership() -> WindowMembership {
        WindowMembership(
            shownSpace: SpaceID(selectedSpaceID),
            selection: Dictionary(
                uniqueKeysWithValues: selectedTabIDs.map { (SpaceID($0.key), ContentID($0.value)) }))
    }

    func webDialogClosed(_ dialog: WebDialog) {
        if webDialog === dialog { webDialog = nil }
    }

    func canNavigateBack(from pageID: UUID) -> Bool {
        tabID(of: pageID).map(canNavigateBackToReferrer) == true
    }

    private func showSavePasswordPrompt(_ request: PagePasswordSaveRequest, url: URL?) {
        guard let window else { return request.respond(.cancel) }
        let key = ObjectIdentifier(request)
        openSaveDeclines[key] = { request.respond(.cancel) }
        DialogSheet.present(on: window) { [weak self] dismiss in
            SavePasswordDialog(host: url?.host(), offersNever: !request.isUpdate) { response in
                self?.openSaveDeclines[key] = nil
                request.respond(response)
                dismiss()
            }
        }
    }

    private func showSavePrompt(_ request: PageAutofillSaveRequest, address: Bool) {
        guard let window else { return request.respond(save: false) }
        let key = ObjectIdentifier(request)
        openSaveDeclines[key] = { request.respond(save: false) }
        DialogSheet.present(on: window) { [weak self] dismiss in
            SaveDialog(
                symbol: address ? "house.fill" : "creditcard.fill", symbolLabel: address ? "Home" : "Card",
                title: address ? "Save Address?" : "Save this card?",
                message: address
                    ? "Saved addresses will appear in auto-fill next time you order something."
                    : "That way, it can be auto-filled next time",
                cancelTitle: address ? "No Thanks" : "Not Now"
            ) { save in
                self?.openSaveDeclines[key] = nil
                request.respond(save: save)
                dismiss()
            }
        }
    }

    private func tabID(of pageID: UUID) -> UUID? {
        pages.first { $0.value.id == pageID }?.key
    }

    func page(id pageID: UUID) -> (any Page)? {
        pages.values.first { $0.id == pageID } ?? peeks.values.first { $0.id == pageID }
    }

    func showPage(_ pageID: UUID) {
        if let ownerID = peekOwner(of: pageID) {
            if ownerID != archivePeekID { show(ownerID) } else { bringToFront() }
        } else if let tabID = tabID(of: pageID) {
            show(tabID)
        }
    }

    private func peekOwner(of pageID: UUID) -> UUID? {
        peeks.first { $0.value.id == pageID }?.key
    }

    private func handle(_ event: PageEvent, for pageID: UUID) {
        if case .closed = event { findInPage[pageID] = nil }
        switch event {
        case .dialog(let dialog):
            if case .beforeUnload = dialog.kind, page?.id != pageID, peek?.id != pageID {
                return dialog.accept()
            }
            dialogs[pageID, default: []].append(dialog)
            peekTransition.restore(pageID)
            if let ownerID = peekOwner(of: pageID), state.tree.tab(ownerID) == nil, archivePeekID != ownerID {
                library = .archive
                archivePeekID = ownerID
            }
            return
        case .dialogDismissed(let dialog):
            return forget(dialog)
        case .permissionRequest(let request):
            permissionRequests[pageID, default: []].append(request)
            return
        case .permissionRequestClosed(let request):
            for window in store.windows { window.forget(request) }
            return
        case .extensionRequest(let request):
            extensionRequests[pageID, default: []].append(request)
            return
        case .extensionRequestClosed(let request):
            return forget(request)
        case .passwordSaveRequest(let request):
            return showSavePasswordPrompt(request, url: page(id: pageID)?.url)
        case .creditCardInfoSaveRequest(let request):
            return showSavePrompt(request, address: false)
        case .addressEntrySaveRequest(let request):
            return showSavePrompt(request, address: true)
        case .webDialog(let dialog):
            if webDialog == nil { webDialog = dialog }
            return
        case .consumedKey(let keyCode, let modifierFlags, let type):
            return webContentDidConsume(keyCode: keyCode, modifierFlags: modifierFlags, type: type, pageID: pageID)
        case .findResult(let result):
            return found(result, on: pageID)
        case .thumbnail(let thumbnail):
            let page = page(id: pageID)
            if let page { store.contentSnapshots.storeSnapshot(thumbnail, of: page) }
            return store.topBarColors.process(thumbnail: thumbnail, ofPage: pageID, at: page?.url)
        case .navigateExternally(let direction):
            if direction == .back { goBack(page(id: pageID)) }
            return
        case .closeCancelled:
            return closeCancelled(pageID)
        case .wantsActivation:
            return showPage(pageID)
        case .openLinkInIncognitoWindow(let url):
            if let ownerID = tabID(of: pageID) ?? peekOwner(of: pageID), let profile = profile(containing: ownerID) {
                openLinkInIncognitoWindow(url, profile.id)
            }
            return
        case .openLinkInLittleWindow(let url):
            return openLittleWindow(.internalLink(url), nil)
        default:
            break
        }
        if let ownerID = peekOwner(of: pageID) {
            switch event {
            case .opened(let opened, let url, let disposition, let byPage):
                place(opened, url: url, disposition: disposition, byPage: byPage, from: ownerID, insidePeek: true)
            case .closed(let sessionID):
                peekEnded(ownerID, sessionID: sessionID)
            default:
                break
            }
            return
        }
        guard let tabID = tabID(of: pageID) else { return }
        switch event {
        case .opened(let opened, let url, let disposition, let byPage):
            place(opened, url: url, disposition: disposition, byPage: byPage, from: tabID, insidePeek: false)
        case .closed(let sessionID):
            pageEnded(tabID, sessionID: sessionID)
        default:
            break
        }
    }

    private func closeCancelled(_ pageID: UUID) {
        peekTransition.restore(pageID)
        let request = store.closing.removeValue(forKey: pageID)
        if case .window(let ownerID, let group?) = request, group.folder != nil,
            !store.closing.values.contains(where: { $0.group == group }),
            let owner = store.windows.first(where: { $0.id == ownerID }),
            let index = owner.closedGroups.firstIndex(where: { $0 == group && $0.steps.isEmpty })
        {
            owner.closedGroups.remove(at: index)
            owner.undoManager?.removeUndos(group.id.uuidString)
        }
        if let tabID = tabID(of: pageID) {
            referrerSelections[tabID] = nil
            store.archivingPins.remove(tabID)
            if request == .auto { store.markViewed(tabID) }
        }
        spaceDeletionEnded(pageID, kept: true)
    }

    private func spaceDeletionEnded(_ pageID: UUID, kept: Bool) {
        guard var deletion = store.deletingSpaces.values.first(where: { $0.closing.contains(pageID) }) else { return }
        deletion.closing.remove(pageID)
        deletion.kept = deletion.kept || kept
        store.deletingSpaces[deletion.id] = deletion.closing.isEmpty ? nil : deletion
        if deletion.closing.isEmpty, !deletion.kept { deletion.window.removeSpace(deletion.id) }
    }

    private func peekEnded(_ ownerID: UUID, sessionID: PageSessionID?) {
        guard let page = peeks[ownerID] else { return }
        runtime.unbind(PageID(page.id))
        dialogs[page.id] = nil
        permissionRequests[page.id] = nil
        extensionRequests[page.id] = nil
        if let request = store.closing.removeValue(forKey: page.id), state.tree.tab(ownerID) != nil {
            archivePeek(page, of: ownerID, saving: true)
            store.windows.first { $0.id == request.windowID }?.remember(
                ClosedPage(
                    id: page.id, title: page.title, url: page.url, place: .peek(ownerID: ownerID),
                    sessionID: sessionID), in: request.group ?? ClosedGroup(undoPrompt: UndoStrings.closePeek))
        }
        if ownerID == archivePeekID { archivePeekID = nil }
        if let page = self.page { focus.request(.peekReturn, page: PageID(page.id)) }
        spaceDeletionEnded(page.id, kept: false)
    }

    private var allowsShiftClickToPeek: Bool { store.peekOnShiftClick && !isLittle }

    private var backgroundPagePolicy: NavigationPolicy {
        let held = NSEvent.modifierFlags.intersection([.option, .command, .shift, .control])
        return held.isSuperset(of: [.command, .option]) && sidebarContext != .incognito
            && LittleBrowserPreferences.opensOnOptionCommandClick ? .littleWindow : .navigate
    }

    func decidePolicy(for pageID: UUID, to url: URL, disposition: OpenDisposition?) -> NavigationPolicy {
        if disposition != nil, !isInSight(pageID) { return .ignore }
        switch disposition {
        case .backgroundTab:
            let policy = backgroundPagePolicy
            guard policy == .navigate, !isLittle, !NSEvent.modifierFlags.contains(.option),
                let tabID = tabID(of: pageID)
            else { return policy }
            return routedPolicy(for: url, from: tabID, background: true) ?? .navigate
        case .splitView: return isLittle ? .navigate : .splitView
        case .foregroundTab:
            guard let tabID = tabID(of: pageID) else { return .navigate }
            return routedPolicy(for: url, from: tabID, background: false) ?? .navigate
        case nil:
            guard let tabID = tabID(of: pageID) else { return .navigate }
            if isLittle { return littleLinkPolicy(for: url) }
            if let policy = routedPolicy(for: url, from: tabID, background: false) { return policy }
            return route(for: url, from: tabID) == nil ? navigationPolicy(for: tabID, to: url) : .newPage
        case .newWindow, .popup: return .navigate
        }
    }

    private func littleLinkPolicy(for url: URL) -> NavigationPolicy {
        if opensInAnotherApp(url) { return .navigate }
        if store.routesInAppLinkToLittleWindow(url) { return .littleWindow }
        return store.routedSpace(for: url, from: selectedSpaceID) == nil ? .navigate : .newPage
    }

    private func routedPolicy(for url: URL, from tabID: UUID, background: Bool) -> NavigationPolicy? {
        if routesToLittleWindow(url, from: tabID) { return .littleWindow }
        guard let route = route(for: url, from: tabID), !route.inOwnProfile else { return nil }
        let opener = pages[tabID]
        Task { [weak self] in self?.openRoutedLink(url, in: route.spaceID, background: background, from: opener) }
        return .ignore
    }

    private func asksRoute(for url: URL, from tabID: UUID) -> Bool {
        guard !isLittle, sidebarContext != .incognito else { return false }
        let asksItsRules = state.keepsAddress(tabID) && state.splitViewID(containing: tabID) == nil
        return asksItsRules ? navigationPolicy(for: tabID, to: url) == .newPage : !opensInAnotherApp(url)
    }

    private func routesToLittleWindow(_ url: URL, from tabID: UUID) -> Bool {
        asksRoute(for: url, from: tabID) && store.routesInAppLinkToLittleWindow(url)
    }

    private func route(for url: URL, from tabID: UUID) -> (spaceID: UUID, inOwnProfile: Bool)? {
        guard asksRoute(for: url, from: tabID), !store.routesInAppLinkToLittleWindow(url),
            let spaceID = store.routedSpace(for: url, from: selectedSpaceID)
        else { return nil }
        return (spaceID, state.space(spaceID)?.profileID == profile(containing: tabID)?.id)
    }

    private func isInSight(_ pageID: UUID) -> Bool {
        peek?.id == pageID || presentedTabIDs.contains { pages[$0]?.id == pageID }
    }

    private func place(
        _ page: any Page, url: URL?, disposition: OpenDisposition, byPage: Bool, from openerID: UUID,
        insidePeek: Bool
    ) {
        let held = NSEvent.modifierFlags.intersection([.option, .command, .shift, .control])
        if isLittle, disposition == .backgroundTab || disposition == .splitView {
            page.drop()
            if let url { frontPage?.load(url) }
            return
        }
        let splits = held.contains(.option)
        let disposition = disposition == .backgroundTab && splits ? .splitView : disposition
        let inWindow =
            disposition == .newWindow
            && (!byPage || insidePeek || !allowsShiftClickToPeek)
        if inWindow, insidePeek || sidebarContext != .global {
            page.drop()
            if let url { openURLInNewWindow(url) }
            return
        }
        guard state.tree.tab(openerID) != nil else {
            guard insidePeek, openerID == archivePeekID else { return page.drop() }
            let tab = makeTab(url: url)
            store.edit { $0.insertTab(tab, atTopOf: selectedSpaceID) }
            createdDates[tab.id] = .now
            install(page, for: tab.id)
            return inWindow ? openWindow(tab.id) : select(tab.id)
        }
        guard let spaceID = spaceToShow(openerID) else { return page.drop() }
        let background = disposition == .backgroundTab
        let asksSplit = disposition == .splitView
        let split = asksSplit && spaceID == selectedSpaceID
        let fromKeptTab = !background && !asksSplit && state.keepsAddress(openerID)
        let routedSpaceID =
            insidePeek || inWindow || asksSplit
            ? nil : url.flatMap { route(for: $0, from: openerID) }.flatMap { $0.inOwnProfile ? $0.spaceID : nil }
        let peeksFromKeptTab =
            fromKeptTab && store.peekFromPinnedTabs && !(disposition == .popup && routedSpaceID != nil)
        if !insidePeek, !inWindow, disposition == .newWindow || peeksFromKeptTab {
            return peek(page, from: openerID)
        }
        let tab = makeTab(url: url, opener: openerID)
        if let routedSpaceID {
            store.edit { $0.insertTab(tab, atTopOf: routedSpaceID) }
            createdDates[tab.id] = .now
            install(page, for: tab.id)
            if background { announceBackgroundTab(tab.id, from: pages[openerID]) } else { show(tab.id) }
            return
        }
        let full = split && state.presentedTabIDs(with: openerID).count >= SidebarSplitViewData.maxNumberSplit
        let splitSpaceID = split && !full ? routedSplitSpace(for: url, from: openerID) : nil
        editSplitView(taking: split && !full ? [openerID] : []) {
            $0.openTab(tab, from: openerID, in: spaceID)
            guard split, !full else { return }
            $0.openInSplitView(tab.id, beside: openerID, in: spaceID)
            if let splitSpaceID, let splitID = $0.splitViewID(containing: tab.id) {
                $0.move([splitID], toSpace: splitSpaceID)
            }
        }
        createdDates[tab.id] = .now
        install(page, for: tab.id)
        if full { return present(.splitViewFull, at: .window) }
        if splitSpaceID != nil { return show(tab.id) }
        guard state.isSelectable(tab.id, in: selectedSpaceID) else { return }
        if background { announceBackgroundTab(tab.id, from: insidePeek ? peeks[openerID] : pages[openerID]) }
        if inWindow { openWindow(tab.id) } else if !background { select(tab.id) }
    }

    private func routedSplitSpace(for url: URL?, from openerID: UUID) -> UUID? {
        guard let url, navigationPolicy(for: openerID, to: url) == .newPage,
            let route = route(for: url, from: openerID),
            route.inOwnProfile
        else { return nil }
        return route.spaceID
    }

    private func peek(_ page: any Page, from openerID: UUID) {
        if let current = peeks[openerID] {
            archivePeek(current, of: openerID, saving: true)
            runtime.unbind(PageID(current.id))
            current.close()
        }
        guard bindPeek(page, at: openerID, in: profile(containing: openerID)?.id) else { return }
        presentPeek(page, openedBy: pages[openerID])
        page.startObservingThumbnails()
    }

    private func presentPeek(_ page: any Page, openedBy opener: (any Page)?) {
        guard peek?.id == page.id else { return }
        peekTransition.present(page.id) { [weak self] in await self?.peekSource(openedBy: opener) }
    }

    func show(_ tabID: UUID) {
        guard let spaceID = spaceToShow(tabID), spaces.contains(where: { $0.id == spaceID }),
            state.isSelectable(tabID, in: spaceID)
        else { return }
        if spaceID != selectedSpaceID {
            library = nil
            selectedTabIDs[spaceID] = tabID
            selectSpace(spaceID)
        } else {
            select(tabID)
        }
        bringToFront()
    }

    private func spaceToShow(_ tabID: UUID) -> UUID? {
        if let space = state.space(containing: tabID) { return space.id }
        guard let profile = profile(containing: tabID) else { return nil }
        if space?.profileID == profile.id { return selectedSpaceID }
        return state.spaces.first { $0.profileID == profile.id }?.id
    }

    private func observe(_ page: any Page, for tabID: UUID) {
        let identity = ObjectIdentifier(page)
        withObservationTracking {
            _ = page.title
            _ = page.url
            _ = page.committedURL
            _ = page.favicon
            _ = page.isLoading
            _ = page.navigationResult
            _ = page.hasFocus
        } onChange: { [weak self] in
            let selections = MainActor.assumeIsolated { self?.selectionCount }
            Task { @MainActor [weak self] in
                guard let self, let page = pages[tabID], ObjectIdentifier(page) == identity else { return }
                save(page, for: tabID)
                if page.hasFocus, presentedTabIDs.contains(tabID), selections == selectionCount {
                    select(tabID, keepingMultiSelection: true)
                }
                observe(page, for: tabID)
            }
        }
    }

    private func settledTitle(of page: any Page) -> String? {
        guard page.url != nil, !page.isLoading, page.navigationResult == .loaded, !page.title.isEmpty else {
            return nil
        }
        return page.title
    }

    private func save(_ page: any Page, for tabID: UUID) {
        updateURLLock(of: page, for: tabID)
        if let flow = store.outlookSignIns[tabID] {
            guard let url = page.url, OutlookAuthorization.isCallback(url) else { return }
            let opener = state.tree.tab(tabID)?.openerID
            let wasSelected = selectedTabID == tabID
            flow.target.finishSignIn(flow.request, callback: url)
            store.edit { $0.removeTab(tabID) }
            if wasSelected, let opener, state.isSelectable(opener, in: selectedSpaceID) { select(opener) }
            return
        }
        let title = settledTitle(of: page)
        store.setSavedPage(tabID, title: title, url: page.url)
        if let tab = state.tree.tab(tabID), leftAddress(tab, page: page) != nil {
            if let title { settledLiveTitles[tabID] = title }
        } else {
            settledLiveTitles[tabID] = nil
        }
        guard sidebarContext != .incognito else { return }
        let favicon = page.favicon
        guard favicon != nil || (page.navigationResult == .loaded && !state.keepsAddress(tabID)) else { return }
        let hasSaved = store.savedFavicon(tabID) != nil
        guard state.takesFavicon(tabID, at: page.url, canGoBack: page.canGoBack, hasSaved: hasSaved) else { return }
        store.setSavedFavicon(tabID, favicon)
    }

    private func pageEnded(_ tabID: UUID, sessionID: PageSessionID?) {
        guard let page = pages[tabID] else { return }
        dialogs[page.id] = nil
        permissionRequests[page.id] = nil
        extensionRequests[page.id] = nil
        let request = store.closing.removeValue(forKey: page.id)
        if state.isFavorite(tabID) {
            release(tabID)
            for window in store.windows { window.placeholders[tabID] = nil }
            if let request { archive(tabID, reason: .manual, closedBy: request, sessionID: sessionID) }
            deselect(tabID)
        } else if store.deletingSpaces.values.contains(where: { $0.closing.contains(page.id) }) {
            release(tabID)
        } else {
            let reason: SidebarArchivedTab.Reason = request == .auto ? .auto : .manual
            end(tabID, reason: reason, closedBy: request, sessionID: sessionID) { _, _ in }
        }
        spaceDeletionEnded(page.id, kept: false)
    }
}
