import AppKit
import ODK
import OdyApplication
import OdyIdentity

@MainActor
protocol WindowLayoutHost: AnyObject {
    var features: WindowFeatures { get }
    var keyBindings: KeyBindingsClient { get }
    var focus: FocusRouter { get }
    var sidebarMode: SidebarMode { get }
    var sidebarWidth: CGFloat { get }
    var librarySection: LibrarySection? { get }
    var lastLibrarySection: LibrarySection { get }
    var showingArchive: Bool { get }
    var spaceIDs: [UUID] { get }
    var selectedSpaceID: UUID { get }
    var selectedTabID: UUID? { get }
    var peek: (any Page)? { get }
    var dialog: PageDialog? { get }
    var extensionRequest: PageExtensionRequest? { get }
    var permissionRequest: PagePermissionRequest? { get }
    var coversWindow: Bool { get }
    var isRegular: Bool { get }
    var showsSidebarPreview: () -> Bool { get set }

    func setSidebarMode(_ mode: SidebarMode)
    func setSidebarWidth(_ width: CGFloat)
    func viewLibrary()
    func exitLibrary()
    func selectSpace(_ space: UUID)
    func holdsSpace(_ space: UUID) -> Bool
    func holdsTab(_ tab: UUID) -> Bool
}

extension WindowScope: WindowLayoutHost {
    var keyBindings: KeyBindingsClient { app.keyBindings }
    var focus: FocusRouter { features.focus }
    var sidebarMode: SidebarMode { chrome.mode }
    var sidebarWidth: CGFloat { chrome.width }
    var librarySection: LibrarySection? { library.section }
    var lastLibrarySection: LibrarySection { library.last }
    var showingArchive: Bool { library.showsArchive }
    var spaceIDs: [UUID] { records.spaces.map(\.rawValue) }
    var selectedSpaceID: UUID { selection.shownSpace.rawValue }
    var selectedTabID: UUID? { selection.current?.rawValue }
    var peek: (any Page)? { peeks.front }
    var dialog: PageDialog? { features.shownDialog }
    var extensionRequest: PageExtensionRequest? { features.shownExtensionRequest }
    var permissionRequest: PagePermissionRequest? { features.waitingPermissionRequest }
    var coversWindow: Bool { front.coversWindow }
    var isRegular: Bool { kind == .regular }

    func setSidebarMode(_ mode: SidebarMode) { chrome.setMode(mode) }
    func setSidebarWidth(_ width: CGFloat) { chrome.setWidth(width) }
    func viewLibrary() { library.view() }
    func exitLibrary() { library.exit() }
    func selectSpace(_ space: UUID) { switching.selectSpace(SpaceID(space)) }
    func holdsSpace(_ space: UUID) -> Bool { records.space(SpaceID(space)) != nil }
    func holdsTab(_ tab: UUID) -> Bool { records.content(ContentID(tab)) != nil }
}
