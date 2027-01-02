import AppKit
import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class WindowScope {
    let app: ApplicationScope
    let records: WindowRecords
    let selection: WindowSelection
    let state: WindowState
    let picks: SidebarPicks
    let departing: DepartingRows
    let pages: WindowPages
    let saving: PageSaving
    let chrome: SidebarChrome
    let library: WindowLibrary
    let hosts: WindowHosts
    let presentation: WindowPresentation
    let switching: TabSwitching
    let opening: TabOpening
    let closed: ClosedTabs
    let archive: WindowArchive
    let closing: TabClosing
    let peeks: WindowPeeks
    let front: WindowFront
    let policy: LinkPolicy
    let others = OtherWindows()
    let dialogs = WebDialogs()
    let splits: SplitEditing
    let placement: PagePlacement
    let keys: KeyConsumption
    let events: PageEvents
    let tabs: TabEditing
    let pageActions: TabPageActions
    let savedAddresses: SavedAddresses
    let folders: FolderEditing
    let moves: ItemMoves
    let links: LinkCopying
    let sidebarQueries: StoreSidebarQueries
    let sidebarMoves: StoreSidebarCommands
    let sidebarCommands: WindowSidebarCommands
    let sidebar: WindowSidebar
    let libraryModel: LibraryViewModel
    let restored: RestoredPages
    let little: LittleWindowState?
    weak var window: NSWindow?
    var bringToFront: () -> Void = {}
    var claimed: CreatedBrowser?
    var afterClose: (() -> Void)?
    var showsSidebarPreview: () -> Bool = { false }
    private(set) lazy var hosting = WindowHosting(scope: self)
    private(set) lazy var usage = WindowUsage(scope: self)
    private(set) lazy var spaces = SpaceEditing(scope: self)
    private(set) lazy var peekActions = PeekActions(scope: self)
    private(set) lazy var barActions = CommandBarPerforming(scope: self)
    private(set) lazy var rowChrome = StoreRowChrome(scope: self)
    private(set) lazy var rows = SidebarRowFacts(scope: self)
    private(set) lazy var paneSurfaces = StorePaneSurfaces(pages: pages)
    private(set) lazy var toolbars = ToolbarTracking(scope: self)
    private(set) lazy var drag = SidebarDrag(sidebar: sidebar, presentation: presentation) { [weak self] in
        guard let self else { return SidebarDrag.Conditions(allowsPageDrop: false, allowsPaging: false) }
        let open = library.section == nil
        return SidebarDrag.Conditions(
            allowsPageDrop: open && !front.coversWindow,
            allowsPaging: open && kind == .regular && features.spaces.creation == nil)
    }

    var id: WindowID { records.window }
    var kind: WindowKind { records.kind }
    var features: WindowFeatures { hosts.features }
    var isOpen: Bool { app.windows.scope(id) === self }

    init(app: ApplicationScope, window: WindowID, kind: WindowKind, space: SpaceID, little: LittleWindowState? = nil) {
        self.app = app
        self.little = little
        let stores = app.stores
        records = WindowRecords(window: window, kind: kind, stores: stores)
        selection = WindowSelection(records: records, shownSpace: space)
        state = WindowState(records: records)
        picks = SidebarPicks(records: records, selection: selection)
        departing = DepartingRows(records: records, state: state)
        pages = WindowPages(runtime: app.runtime, records: records, selection: selection)
        saving = PageSaving(
            records: records, selection: selection, pages: pages, favicons: app.favicons, locks: app.locks)
        chrome = SidebarChrome(window: kind.isPrivate ? nil : window)
        library = WindowLibrary(home: app.home, kind: kind)
        hosts = WindowHosts(app: app, window: window, kind: kind)
        let features = hosts.features
        let source = StorePresentationSource(window: window, stores: stores, runtime: app.runtime)
        source.refine = { [pages] id in
            guard let page = pages.page(id.rawValue) else { return nil }
            if page.crash != nil { return .crashed(id) }
            return page.isReadyToDisplay ? .live(id) : .loading(id)
        }
        presentation = WindowPresentation(window: window, source: source)
        switching = TabSwitching(
            records: records, selection: selection, state: state, pages: pages, picks: picks, departing: departing)
        let waiting = features.navigation.waiting
        opening = TabOpening(
            records: records, selection: selection, state: state, pages: pages, switching: switching,
            waiting: waiting)
        closed = ClosedTabs(window: window, stores: stores, undo: features.undo)
        archive = WindowArchive(window: window, stores: stores)
        closing = TabClosing(
            records: records, selection: selection, state: state, pages: pages, switching: switching,
            closed: closed, undo: features.undo)
        peeks = WindowPeeks(
            records: records, selection: selection, pages: pages, library: library, controller: features.peek,
            transition: features.peekTransition, requests: app.features.requests, switching: switching,
            undo: features.undo)
        front = WindowFront(records: records, selection: selection, pages: pages, peeks: peeks, library: library)
        policy = LinkPolicy(
            records: records, selection: selection, pages: pages, front: front, saving: saving, locks: app.locks
        ) { [app] in app.router }
        splits = SplitEditing(
            records: records, selection: selection, state: state, pages: pages, switching: switching,
            presentation: presentation, waiting: waiting)
        placement = PagePlacement(
            records: records, selection: selection, pages: pages, switching: switching, opening: opening,
            splits: splits, peeks: peeks, policy: policy, front: front, others: others)
        keys = KeyConsumption(
            front: front, pages: pages, peek: features.peek, toasts: features.toasts, bindings: app.keyBindings)
        events = PageEvents(
            records: records, selection: selection, pages: pages, peeks: peeks, closing: closing,
            placement: placement, keys: keys, dialogs: dialogs, features: features, others: others,
            snapshots: app.snapshots, barColors: app.topBarColors)
        tabs = TabEditing(records: records, selection: selection)
        pageActions = TabPageActions(
            records: records, selection: selection, state: state, pages: pages, switching: switching, picks: picks,
            favicons: app.favicons, splits: splits)
        savedAddresses = SavedAddresses(records: records, selection: selection, pages: pages)
        folders = FolderEditing(
            records: records, selection: selection, state: state, picks: picks, switching: switching,
            closing: closing)
        moves = ItemMoves(
            records: records, selection: selection, pages: pages, switching: switching, picks: picks,
            undo: features.undo, transfers: app.storage.transfers, others: others)
        links = LinkCopying(
            records: records, selection: selection, pages: pages, front: front, peeks: peeks, picks: picks)
        sidebarQueries = StoreSidebarQueries(window: window, stores: stores)
        sidebarMoves = StoreSidebarCommands(window: window, stores: stores)
        sidebarCommands = WindowSidebarCommands(moves: sidebarMoves)
        sidebar = WindowSidebar(window: window, queries: sidebarQueries, commands: sidebarCommands)
        let libraryHost = StoreLibraryHost()
        libraryModel = LibraryViewModel(
            dependencies: LibraryDependencies(
                downloads: app.downloads, captures: app.features.captures, archive: archive, history: libraryHost,
                host: libraryHost))
        restored = RestoredPages()
        hosts.library = libraryHost
        hosts.attach(self)
        restored.scope = self
        sidebarCommands.scope = self
        wire()
    }
}
