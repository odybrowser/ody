import ODK
import OdyApplication
import OdyIdentity
import SwiftUI

@MainActor
struct SidebarTray {
    let extensions: WindowExtensions
    let sidebar: WindowSidebar
    let chrome: any SidebarRowChrome
    let layout: WindowLayoutController
    let showsToolbar: Bool

    func extensions(beside list: FavoritesList) -> [ExtensionAction] {
        guard !showsToolbar else { return [] }
        return PinnedExtensionLayout.trayActions(
            extensions.pinnedActions(for: list.profile), sidebarWidth: layout.sidebarWidth,
            hasFavorites: !list.tiles.isEmpty)
    }

    func extensionsHeight(beside list: FavoritesList) -> CGFloat {
        let height = PinnedExtensionsGrid.height(for: extensions(beside: list).count, in: layout.sidebarWidth)
        return height > 0 ? height + 8 : 0
    }

    func height(above space: SpaceID, drag: SidebarDrag?) -> CGFloat {
        guard let list = sidebar.favorites(of: space) else { return 0 }
        let grid = FavoritesGrid(
            sidebar: sidebar, chrome: chrome, layout: layout, space: space, list: list, drag: drag)
        return max(grid.height + extensionsHeight(beside: list), showsToolbar ? 0 : 8)
    }
}
