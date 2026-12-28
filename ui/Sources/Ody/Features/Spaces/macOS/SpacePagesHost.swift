import AppKit
import OdyApplication
import OdyIdentity

enum SidebarKind { case main, incognito, standalone }

struct SpaceCardRows {
    let pinned: [SidebarOutline.Row]
    let ordinary: [ContentID]
}

@MainActor
protocol SpacePagesHost: AnyObject {
    var spaces: [SpaceEntry] { get }
    var shownSpace: SpaceID { get }
    var kind: SidebarKind? { get }
    var coversWindow: Bool { get }
    var showsLibrary: Bool { get }
    var window: NSWindow? { get }
    var editingFolder: UUID? { get }
    var reveals: Int { get }
    var revealedRow: UUID? { get }

    func select(_ space: SpaceID)
    func togglePinnedSection(of space: SpaceID)
    func hasTabs(in space: SpaceID) -> Bool
    func clearTabs(in space: SpaceID)
    func clearsAllTabs(in space: SpaceID) -> Bool
    func moveAllToMainWindow(into space: SpaceID)
    func cardRows(of space: SpaceID) -> SpaceCardRows
    func askNewProfileForCreation()
}

extension SpaceMenu {
    @MainActor
    init(features: WindowFeatures, layout: WindowLayoutController, space: SpaceEntry) {
        let commands = features.commands
        self.init(
            commands: commands, spaces: features.spaces, profiles: features.profiles, space: space,
            changeIcon: {
                features.spacePages.select(space.id)
                layout.iconPickerSpaceID = space.id.rawValue
            }, rename: { commands.perform(.spaces(.renameSpace(space.id))) },
            editTheme: { commands.perform(.spaces(.editThemeOf(space.id))) })
    }
}
