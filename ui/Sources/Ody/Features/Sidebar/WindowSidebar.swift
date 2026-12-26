import OdyDomain

@MainActor
package final class WindowSidebar {
    package let window: WindowID
    package let queries: any SidebarQueries
    private let commands: any SidebarCommands

    package init(window: WindowID, queries: any SidebarQueries, commands: any SidebarCommands) {
        self.window = window
        self.queries = queries
        self.commands = commands
    }

    package var shownSpace: SpaceID? { queries.shownSpace }

    package var selection: [ItemID] { queries.selection }

    package func outline(of space: SpaceID) -> SidebarOutline? { queries.outline(of: space) }

    package func current(in space: SpaceID) -> ContentID? { queries.current(in: space) }

    package func tab(_ content: ContentID, in space: SpaceID) -> TabRowState? { queries.tab(content, in: space) }

    package func folder(_ folder: FolderID, in space: SpaceID) -> FolderRowState? {
        queries.folder(folder, in: space)
    }

    package func split(_ tab: TabID, in space: SpaceID) -> SplitRowState? { queries.split(tab, in: space) }

    package func favorites(of space: SpaceID) -> FavoritesList? { queries.favorites(of: space) }

    package func pager(_ spaces: [SpaceID?], holdsExtensions: (FavoritesList) -> Bool) -> SidebarPager {
        SidebarPager(
            pages: spaces.map { space in
                guard let space, let list = queries.favorites(of: space) else { return nil }
                return SidebarPager.Page(
                    space: space, profile: list.profile, favorites: list.membership,
                    holdsExtensions: holdsExtensions(list))
            })
    }

    package func perform(_ command: SidebarCommand) { commands.perform(command) }
}
