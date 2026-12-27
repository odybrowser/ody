# Favorites

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

How the grid pages with the Spaces, and how a tile is dragged, is described in
[sidebar outline, rows and drops](../sidebar-outline/README.md).

Favorites belong to one Space. Windows showing that Space share the
same ordered grid, even if their ordinary tabs differ. Another Space
using the same profile has its own grid. The [legacy importer](../tab-model/README.md#converting-the-legacy-state)
copies the former profile list into each Space.

The grid has Arc's measured shape: 47 pt tiles with 8 pt gaps filling the row, the
column count from the tile count (⌈n / 4⌉ rows, ⌈n / rows⌉ columns), the last
row left-aligned, and each tile a favicon and nothing else, no title and no
tooltip. A tile whose tab has no page shows its saved favicon, as in Arc, and
the first letter of its host when its page never showed one, Ody's own. The
selected tile has a lighter fill; Arc tints it from the favicon, which
isn't copied. While the Favorite's Peek shows, the tile carries the Peek page's
favicon on its top-right corner. With no Favorites the grid is one dashed empty
tile to drop on, Ody's own; Arc's empty grid wasn't observed.

A tab becomes a Favorite by dragging its row into the grid, where it lands
before the tile it is dropped on or at the end when dropped beside the tiles,
as Arc inserts at the drop position, or by the command bar's Favorite Tab, which appends,
as Arc's command-bar command does; Arc's menus have no such item and neither
have Ody's. Tiles move by the same drag. Removing a Favorite archives it
under its Space. Older Archive entries can lack a Space. Unfavoriting
moves the tab into the window’s ordinary list. Deleting a Space archives
its Favorites along with its other tabs.

Selecting a tile can [bring a page from another window](../../learn/page-ownership/README.mdx).
A split occupies one tile and can have a page per destination. As with a
pin, `reportPage` preserves the saved address and updates the stored
title only at that address. A live page can navigate elsewhere.

<details>
<summary>Earlier interaction observations and Arc comparison</summary>

A click selects the Favorite and shows its one live page, made from the saved
URL on the first selection as for any tab; the page serves every Space of the
profile and every window, moving as other pages do. Selection is per Space, as
in Arc: each Space remembers which Favorite it showed, and a Space switch shows
the other Space's own selection or nothing. A Favorite keeps its address like a
pinned tab: same-host links navigate it in place and it stays at the new
address across selections, while the window title and the address field read
the live page. Cross-host links and the rest open a Peek, which hides and
returns with the Favorite across a Space switch, and whose ✕, ⌘W, backdrop
click and the window's close archive it under no Space, as Arc files a
Favorite's Peek under no Space chip; its Expand and its `target=_blank` tabs go
to the top of the shown Space's unpinned section, after earlier children. Close
Tab ⌘W on a Favorite only deselects it, returning to the previous live tab, and
when the page has left the saved URL it first reloads that URL in the
background, as Arc does; the page stays alive. A ⌘-click on a tile whose page
is live in the window moves that page, as it is, to a new tab at the top of the
shown Space's unpinned section, loads the Favorite's saved URL afresh, selects
the Favorite and shows New Tab Created, as Arc does; with no page there it only
selects. A page that ends on its own
leaves the tile without one. Closing a Space's last tab falls back to the first
Favorite when no earlier tab is live, Ody's own. New windows and new Spaces start
with nothing selected, as in Arc. ⌘1–⌘9 count Favorites first, then pinned,
then unpinned, as Arc does, and Next and Previous Tab cycle through the same
list. Whether Arc reopens a navigated Favorite at its saved URL
after a relaunch is unknown; Ody saves only the Favorite's address, so it does.

</details>

## Decisions that moved with their members

Kept from the files Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Sidebar views and native code

From `AppTray/AppTrayVisualEffect.swift`, split into `Features/Sidebar/macOS/AppTrayVisualEffect.swift`, `Features/Sidebar/macOS/SplitAppTrayVisualEffect.swift`, `Features/Sidebar/SplitTileLayout.swift`.

- **`AppTrayVisualEffect`**: Arc's `AppTrayVisualEffectImageProvider`: the tile's favicon blurred by 5 px and pushed to saturation 1.5, brightness 0.05, contrast 0.85 at its own size, then drawn (tile width ÷ 5) × 16 pt square on the tile's centre.
- **`AppTrayVisualEffect.image`**: Arc filters the 32 px favicon its cache keeps; Ody's live favicons are brought to that size first.
- **`AppTrayRing`**: Arc's `AppTrayItemSelectionOutlineView`: the same image through a 2 pt ring inside the tile's edge, an even-odd cut of a 12 pt corner rounded rect and a 10 pt one inset by 2.
- **`SplitTileLayout`**: A split Favorite's parts as seen in Arc, 2 pt apart: two panes side by side, and three or four in two columns filled top to bottom, so a third pane takes the whole right column.
- **`SplitTileLayout.gaps`**: The 2 pt gaps between the parts.
- **`SplitAppTrayVisualEffect`**: Arc's tile image for a split Favorite: each pane's filtered favicon at 12 pt's size, centred on the pane's part of the tile, a later one over an earlier with no clip.
- **`SplitAppTrayRing`**: Arc's selection ring on a split Favorite, with the gaps between its parts drawn in it.

### Tab views and native code

From `AppTray/TabIconImage.swift`, now `Features/Tabs/macOS/TabIconImage.swift`.

- **`TabIconImage`**: A tab's icon drawn as a favicon would be, for what reads a favicon's colours: a tile's tint and ring.

Related: [Sidebar state](../sidebar/README.md) · [Peek](../peek/README.md) · [Saved state and recovery](../saved-state/README.md).

Return to the [feature inventory](../README.md).
