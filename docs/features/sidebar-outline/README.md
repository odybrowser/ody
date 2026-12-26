# Sidebar outline, rows and drops

Ody implementation notes. [Presentation](../../decisions/presentation/README.md)
describes the intended design and the [presentation briefs](../../decisions/migration/presentation/README.md)
the work. This page records what briefs 22–24 built: how a row gets
what it shows, how Favorites and extension controls page with the Spaces, and
how a drag becomes an edit. [Sidebar state](../sidebar/README.md) and
[sidebar motion](../sidebar-motion/README.md) describe the look and the
motion, which did not change.

This code runs on a standard launch. Every tab, split and folder row, every
Favorite tile and the drag session read a `WindowSidebar`: a set of queries
and a set of commands for one window. The answers still come from the legacy
records through [boundary adapters](#the-legacy-boundary), and the legacy
JSON files are still the only ones written. The store-backed queries and commands answer
the same protocol over the [candidate](../tab-model/README.md).

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/Ody/Features/Sidebar` | `OdyApplication` | `WindowSidebar`, `SidebarQueries`, `SidebarOutline` and its folding, the row states, `SidebarCommand`, `FavoritesList`, `SidebarPager`, `SidebarGrab`, `DropPlacement`, `SidebarDropPlan`, `SidebarReversals`, and the store-backed queries and commands. |
| `ui/Sources/Ody/Features/Sidebar/macOS` | `Ody` | The tab, split and folder rows, the Favorites grid and tiles, the folder and split menus, `SidebarDrag`, its drop line, preview and link drop, and `SidebarRowChrome`. |
| `ui/Sources/Ody/LegacyBoundary/Sidebar` | `Ody` | The adapters over `WindowModel` and the rehearsal steps and reports. |

The Space pager, the header, the dock and the tray stay in `App/` and
`SidebarUI/` and still read `WindowModel`. They were split into smaller files
and their rows now come from here.

## The outline and its rows

`outline(of:)` gives one Space's rows for this window: the pinned rows, then
the ordinary ones. A row has its item, its kind (a tab with its content, a
split with its contents, a folder with whether it is open or peeked), its
depth, the list it sits in and its index there. `OutlineFolding` leaves out
what a closed folder hides and keeps the current tab's row in sight under a
closed folder, as a peek.

A row view holds an ID and asks for its own state.

| Query | Gives |
| --- | --- |
| `tab(_:in:)` | `TabRowState`: title, saved title, icon, subtitle, whether it is current, selected, picked, pinned, audible, muted, recording or has a Peek, and what its close control does. |
| `split(_:in:)` | `SplitRowState`: the panes with their titles, name and icon, orientation, whether a pane can be added, and the Spaces it can move to. |
| `folder(_:in:)` | `FolderRowState`: title, icon, whether it is managed, holds tabs, can nest, and its destinations. |
| `favorites(of:)` | `FavoritesList`: the tiles in order, their membership and profile. |

Each query reads only what its row shows, so a page that changes its title,
icon or playback redraws its own row. The outline does not change with it,
and order, scroll position and a drag in progress are kept. A row
that needs native chrome the queries cannot give, such as a favicon image or
a live-folder menu, gets it from the narrow `SidebarRowChrome`.

Everything a row does is a `SidebarCommand` handed to `perform`.

## Favorites and extension controls

`SidebarPager` takes the Spaces in page order and groups neighbours into
runs. A run of Favorites shares one `FavoritesList.Membership`; a run of
extension controls shares one profile. One grid or tray is drawn per run and
stays in place while the Spaces inside the run page under it. Between runs it
travels with its Space.

| Source | Favorites membership |
| --- | --- |
| Legacy adapter | The profile: Spaces on one profile share one grid, as the legacy records hold them. |
| Store queries | The Space: each Space has its own list. |

A private window has no Favorites and no extension run.

## Dragging

Native geometry and placement are separate.

`SidebarDrag` is the pointer session. It knows frames: rows, lists, the
Favorites grid and its tiles, the dock's Space items, the page area. From a
point it works out a `DropPlacement` and where to draw the line, and it runs
the timers: the 0.19 s dwell before a row offers to join, edge paging and the
dock's hover. It holds no records and makes no edit.

| Placement | Means |
| --- | --- |
| `favorites(space, index:)` | A tile slot, counted among the other tiles. |
| `list(list, index:)` | A position in the pinned list, the ordinary list or a folder, counted before the move. |
| `into(folder)` | The end of a folder. |
| `join(row, last:)` | Onto a row, making or extending a split. |
| `panes(proposal)` | Into the page area: replace a pane or insert beside one. |

A `SidebarGrab` names the lead item, every member and where it came from.
While the pointer moves the session asks `accepts(_:at:)`, so a target is
only offered where the drop would be taken. On release it calls
`drop(_:at:)`, which decides again from the records as they are then. A
target that went away during the drag, or one a second window changed, is
refused and nothing moves.

`SidebarDropPlan` is the store's side of that decision. It turns a grab and a
placement into `TabEdit`s, converts the index to the list as it will be once
the grabbed items are out, and accepts only if the store reports no rejection
for the whole draft.

## Commands and undo

| Adapter | Does |
| --- | --- |
| `LegacySidebarCommands`, `LegacyDrop` | Call the window model's existing operations. Undo and Redo go to the window's undo manager, which records what it did before: a folder's deletion, closes and Space operations. A drag move registers no undo step, as before. |
| `StoreSidebarCommands` | Commit the plan's edits to the owning store and keep each step with its inverse for `undo` and `redo`. Folder edits, split naming and separation are handled here; anything else goes to a fallback. Deleting a folder that still holds tabs goes there too, since closing tabs belongs to the window's close group. |

The domain derives no inverse for a join, a separation or a removal.
`SidebarReversals` composes one from the records as they stand before the
edit.

| Change | Its inverse |
| --- | --- |
| A drop that joins a tab or inserts a pane | Separate each content into its old tab, restore every place in one edit, put back names and icons, then set the target's layout. A join rebuilds the layout from its orientation alone, so the sizes come from the one kept here. |
| A pane replaced in a split | Separate the new content, join the replaced one back at its index, then restore the place and the layout. The replaced pane's tab sits in the list until it is joined back, which is why the place comes after it. The replacement keeps the split's orientation. |
| Separation from the menu | Join the new tab back at the pane's index and set the layout. |
| A deleted folder | The folder and the folders inside it, inserted where they were. |

Every other change these commands commit has the domain's own inverse,
[guarded](../tab-model/README.md#edits) by what the change left. That
includes the first name of a folder that never had one, which Undo makes
unnamed again, and a move that takes tabs out of a live folder, which Undo
puts back in their folder, at their positions and with their live links,
however many were moved at once.

- **Undo and Redo each keep the inverse of what they just replayed.** Undo
  commits a step's inverse and files the inverse of that commit as the redo,
  and Redo does the same the other way. So a redo is guarded like an undo: it
  moves a tab out of its live folder again and drops the link only while the
  tab is still where the undo put it. Where the replayed edits have no
  derived inverse, as the composed ones for a join, the step keeps the edits
  it had.
- **A refused replay is one press that does nothing.** The step is dropped,
  nothing is overwritten and the step before stays reachable. An undo is
  refused when another window has renamed the folder since, moved the tab
  again, removed the live folder, or when the folder lists the link again.
- **A commit that changes nothing is no step** and leaves Redo alone, as an
  empty name on a named folder does.

## The legacy boundary

`LegacySidebarQueries` and `LegacyTabRow` read `SidebarState` and the window
model and answer in domain IDs. A plain tab's UUID is its tab and content ID,
a split record's ID is its tab ID, a folder's and a Space's are their own.
`LegacyRowChrome`, `LegacyUnreadBadge` and `LegacyLiveFolderMenu` supply the
chrome whose owners move later. `WindowModel` owns the window's `SidebarDrag`
so that a rehearsal can reach the same session a pointer drives.

## Exercising it

The [candidate's rehearsal](../tab-model/README.md#the-disposable-configuration)
gained sidebar steps.

| Step | Does |
| --- | --- |
| `sidebar` | Reports each window's rows per Space with their titles and flags, legacy and stored, whether the two outlines agree, and whether a Space's order changed since the last report. |
| `favorites` | Reports each Space's list, the Favorites and extension runs, and what a private window lists. |
| `rowCommand`, `storedCommand` | Perform a `SidebarCommand` by name through the window's commands, or through the store-backed ones. The stored step reports a command it passed on to its fallback and how many steps Undo and Redo hold. |
| `newFolder` | Makes a folder around rows, or an empty one. |
| `drag`, `release` | Begin or move a drag at a point described against the window's real frames (a row's band and side, an indent, a tile, a page edge, a dock item, the header) and report the target, the line and the proposal. `release` drops. |
| `drop` | Asks for a placement directly, on the legacy commands or with `stored` on the store's, and reports whether it was accepted and applied. |

The stub's `describe` control sets a page's title, icon and playback, which
stands in for a page changing them.

## Limits

- A scripted drag moves the session over the real frames. It presses no
  mouse button, so the row gesture, the haptic, edge paging and the dock's
  hover timer were not exercised from a pointer.
- The swipe between Spaces was not driven. Its runs and the shift each run
  applies are reported.
- A link dragged from another app was not exercised. The store-backed `open`
  takes no link.
- `StoreSidebarCommands` keeps its steps on its own stack, and the window's
  closes are on the window's undo manager. The two are not yet one order.
- A stored drop into a Space of another profile is refused. That move belongs
  to the [transfer](../storage/README.md#moving-a-tab-to-another-profile).
- The header's address controls, the tab menu and the extension grid keep
  their legacy readers until briefs 30, 27 and 32.

## Temporary adapters

The adapters in `LegacyBoundary/Sidebar/`, the legacy views that still read
`WindowModel` and the drag session's owner each have a removal condition. See
the [migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-5--presentation-and-sidebar).

## Decisions that moved with their members

Kept from the files this work split or rewrote, where they stood as comments.
Members that moved are named where they are now.

### The sidebar's frame, dock and rows

From `SidebarView.swift`, split into `SidebarView.swift` and `SidebarUI/{SidebarDock,SpaceDeletion,PinnedExtensionsGrid,TabFavicon,SplitViewCountBadge}.swift`. The tab row is `Features/Sidebar/macOS/TabRow.swift` with `TabRowParts.swift` and `TabRowLabel.swift`, and the Favorites are `FavoritesGrid`, `FavoriteTile`, `FavoriteSplitTile` and `FavoritesHint`.

- **`SidebarView.body`**, at `let showsBanner = model.softwareUpdate.sidebarBanner != nil`: As seen in Arc: the list gives the banner its height at once, and the card grows over what it gave up. The banner is 6 pt in from the sidebar's sides and 6 pt above the dock.
- **`SidebarView.body`**, at `.task(id: overLibraryButton || overFlyout) {`: As Arc's hover regions: the button or the flyout keeps it up, and it outlasts the gap between them.
- **`SidebarView.body`**, at `.onChange(of: model.library == nil) {`: The sidebar stays mounted under the Library, where the pointer's leaving isn't reported.
- **`SidebarView.body`**, at `.environment(\.sidebarRevealsControls, pointerInside || layout.sidebarPr…`: As Arc: the floating panel brings them in with it.
- **`SidebarView.spaces`**: Arc's dock as measured: 8 pt in from the sidebar's edges, a 32 pt Library button and plus with the Space items 2 pt from them, centred 25 pt above the bottom. On the Create a Space page the Library button and the plus go. Ody's own, by the author's decision: they fade in place as the Create a Space slot comes in, as open-arch's.
- **`SidebarView.spaces`**, at `let fade = (1 - creation) * (model.spaceCreation == nil ? 1 : 0.86)`: As measured in open-arch's recording: its disabled buttons sit at 0.86 of their fade while the panel is in.
- **`DockHoverFill`**: As Arc's: the Library button and the plus take the Space items' hover fill.
- **`EnvironmentValues.sidebarRevealsControls`**: Arc's one "pointer is in the sidebar" state, which shows the URL field's buttons and Clear together.
- **`SpaceDeletion.confirm`**: As Arc's `beginDeleteSpace`: a Space with tabs asks in Arc's dialog on the window first.
- **`SidebarDock`**: Arc's `SidebarDockView`: one item per sidebar page, so the Create a Space panel's too at its slot. Each slot is clamp(width / items, 8, 34) wide and 32 tall, and the row is centred. Below 22 the dock is compact: the current and the hovered item take 22 and the others share the rest, at least 8 each, scrolling once they don't fit. Ody's own, by the author's choice: the current item keeps its icon and slot while another is hovered, where Arc's becomes a 4 pt dot and gives the hovered one its slot.
- **`SidebarDock.creationIndex`**: Where the Create a Space slot last was, so it collapses there.
- **`SidebarDock.body`**, at `let items = self.items`: Ody's own, by the author's decision, as open-arch: the Create a Space slot stays, at no width while the panel is closed, and grows with the dock's progress, the Spaces re-centring around it, where Arc's comes and goes with the page.
- **`SidebarDock.body`**, at `let paged =`: As Arc: in the compact dock the hovered item is drawn as the current one. As open-arch, the Spaces dim as the Create a Space slot comes in, and its dot is the current one.
- **`SidebarDock.body`**, at `ScrollViewReader { proxy in`: As Arc's: a Space change centres the current item over 0.16 s. Ody's own, by the author's choice: it is centred at once as the dock appears or resizes too, where Arc's stays at the start.
- **`SidebarDockItem`**: Arc's `SidebarDockItemView`. A Space's icon cross-fades between a grey resting copy and an active one in the Space's own theme colour; a Space without an icon is a dot. `selection` is how far the item is the current one.
- **`SidebarDockItem.content`**: As Arc's `LayoutTraits`.
- **`SidebarDockItem.tint`**: As measured on Arc, the hovered or current icon takes its own Space's `maxContrastColor`, not the window's. Ody's own: a Space without a theme stays grey, as Arc's icon colour is optional and its source isn't traced.
- **`RestingEmoji`**: Arc draws a resting emoji through `CIColorMonochrome` in grey 0.5 (light) or 0.8 (dark).
- **`PinnedExtensionsGrid`**: Arc's `AppTrayCollectionViewLayout` section 0 for pinned extensions that overflow the URL pill: 28 pt tiles with 8 pt gaps and 9 pt corners, filling the row evenly with no 4-column cap.
- **`FavoritesGrid`**: Arc's grid (`AppTrayCollectionViewLayout`): tiles 47 pt tall with 8 pt gaps filling the row, at most four and never narrower than 47 pt; columns from the count as `rows = ⌈n / most⌉`, `cols = ⌈n / rows⌉`, the last row left-aligned. While a drag is over it, the grid makes the slot it would land in and the tiles slide to their new places as Arc's do.
- **`Slot.isLifted`**: The dragged tile: out of the layout but mounted, so its drag goes on.
- **`FavoritesGrid.slots`**: The tiles as the drag leaves them: a dragged tile has left its place, and the slot opens where it would land.
- **`FavoritesGrid.height`**: What the grid takes of the sidebar's height, so a Space's page starts under its profile's grid. It changes at once, so the list jumps as Arc's does.
- **`FavoriteTile`**: Arc's `AppTrayItemViewAppKit`, back to front: the selected white card and its shadow, the favicon's tint, the body's fill (none when selected), the selection ring and the favicon. A tile has no button and no tooltip.
- **`FavoriteTile.press`**: As Arc's `onDidSelectAppTraySidebarCell`: a single press with ⌘ alone separates the page, any other selects.
- **`FavoriteTile.body`**, at `let favicon = tab.icon.map(TabIconImage.image(for:)) ?? model.favicon(fo…`: As seen in Arc: the icon takes the favicon's place, and the selected tile's tint and ring follow its colour.
- **`FavoriteTile.body`**, at `.overlay(alignment: .topLeading) {`: Arc's tiles carry the recording dot too (AppTray's `recordingIndicatorView`); the corner is Ody's own.
- **`FavoriteSplitTile`**: A split Favorite as seen in Arc: one tile with a 12 pt favicon centred on each pane's part, two parts side by side and three or four in a 2 × 2 grid. Selected, one card with the panes' favicons' tint and ring, the ring also between the parts; not selected, the tile's card cut into its parts, 2 pt apart. A press selects the split with the pane the window focused in it last, and drags it whole as a tile's does.
- **`FavoriteSplitTile.body`**, at `if let icon = data?.icon {`: As seen in Arc: a split Favorite with an icon is one tile with only the icon. Its look selected, with no favicon to tint by, is Ody's own.
- **`FavoriteSplitTile.body`**, at `shape.fill(hovering ? theme.itemHoveredFill : theme.itemFill)`: As seen in Arc: the parts light together under the pointer, never one alone.
- **`FavoriteSplitTile.body`**, at `Button("Share Split View…") {}.disabled(true)`: As seen in Arc's tile menu: no Rename… and no Remove Favorite; Archive Item archives its tabs.
- **`FavoriteSplitTile.body`**, at `Button("Duplicate") { model.duplicateSplitView(splitID) }`: LIKELY as the cell's: the copy right after it, among the Favorites.
- **`PeekBadge`**: Arc's `ModalV2SidebarBadgeView`; with no favicon, the grey square measured in Arc.
- **`RecordingDot`**: Arc's recording dot, before the favicon while the tab's page uses the camera or microphone.
- **`TabFavicon`**: A row's favicon as Arc's: 16 pt with 4 pt corners, or its `EmptyFavicon`, a 14 pt square in the palette's `maxContrastColor` at the image's 0.28.
- **`TabMuteButton`**: Arc's `sidebarTabCellMuteButton`: 26 pt after the favicon while the page plays sound, the speaker struck through while muted.
- **`ShareThisTabButton`**: Arc's `shareTabButton`, before the close button while a tab share could switch to the tab.
- **`TabHighlightRing`**: Arc's `TabHighlightView`: two 2 pt rings on the card inset by 1, the second dashed and at 0.8 opacity, yellow under black for Developer Mode and yellow under yellow for a shared tab.
- **`TabHighlightRing.body`**, at `let count: CGFloat = rect.width < 210 ? 60 : rect.width < 346 ? 80 : 100`: As Arc: equal dash and gap, the rounded rect's perimeter over 60, 80 or 100 by its width.
- **`TabRow`**: Arc's tab cell: a 40 pt row with a 36 pt card, selected on mouse-down, its button only under the pointer. Reads the model itself, so a change to its tab's page, Peek or selection re-renders the row alone.
- **`Place`**: As Arc's Spaces cards: the same cell, with no selection drawn, always ✕, the saved title, and a click that leaves the Library for the tab on mouse-up.
- **`TabRow.renameEndingClick`**: The press that closed the field, so it doesn't open it again as a second click on the tab.
- **`TabRow.clickRenames`**: A plain press on the current tab, which opens the field on mouse-up unless it drags.
- **`TabRow.picking`**: A ⌘- or ⇧-click, which changes the multi-selection and drags nothing.
- **`TabRow.heldMembers`**: As AppKit's outline view: a press on a multi-selected row, which drags the selection or, let go, selects the row alone.
- **`TabRow.body`**, at `let subtitle =`: As Arc's row: Developer Mode's host wins over a PR's author and state.
- **`TabRow.body`**, at `let selected = current && (spaceID != model.selectedSpaceID || model.com…`: As Arc: the New Tab row takes the selected look while the bar makes a tab.
- **`TabRow.body`**, at `let multiSelected =`: As seen in Arc: the selected tab keeps its card, and under the ⌘T bar it is drawn as the others.
- **`TabRow.body`**, at `let glyph: SidebarCellButton.Glyph =`: As Arc's `closeButtonAction`: a pinned tab that is shown, or has left its address, keeps its pin.
- **`TabRow.body`**, at `let highlight: TabHighlightRing.State? =`: As Arc's `tabHighlightState`: a shared tab's ring, selected or not, wins over Developer Mode's, which shows only on the current row or one the window shows.
- **`TabRow.body`**, at `clickRenames =`: As the author has seen in Arc: a click on the current tab renames it.
- **`TabRow.body`**, at `.simultaneousGesture(TapGesture(count: 2).onEnded { if !inCard { beginRe…`: As Arc's: the first click selects, the second opens the field.
- **`TabRow.body`**, at `.opacity(!inCard && drag?.settling == true && (drag?.stack.first?.id ?? …`: As Arc's drop: the row is in its new place at once, under the copy settling onto it.
- **`TabRow.body`**, at `.keyframeAnimator(initialValue: 1.0, trigger: bounces) { content, scale …`: As measured on Arc's −: the row drops to 0.89 and springs back.
- **`TabRow.body`**, at `.popover(`: As seen in Arc: the picker hangs below the row, its arrow at the favicon.
- **`TabRow.press`**: As Arc's outline view: ⌘ toggles the row in the multi-selection and ⇧ selects the range to it. Ody's own: with ⌥ held it is a plain press, which selects the row alone.
- **`TabRow.renameField`**: As Arc's: Return keeps the name, and Escape or, as the author has seen, a click away gives the old one back. Ody's own: a name left as it was isn't stored as the tab's.

### The header

`SidebarHeader.swift` keeps these members. Brief 30 owns its address controls.

- **`SidebarHeader`**: Arc's header: the window buttons 13 pt in, centred in a 40 pt row 4 pt below the window's top, then the sidebar toggle at x 77 and back, forward and reload ending 6 pt from the sidebar's edge, 32 pt buttons on the same line, over the URL field. With the toolbar shown the last three are on the page, and the header ends 36 pt down. Ody's own: a sidebar too narrow for all of them drops those three; what Arc's header drops is unknown.
- **`SidebarHeader.body`**, at `let shift = layout.addressFieldShift`: As Arc: the Create a Space panel takes the URL field's place. While the panel comes or goes the field goes with the Space's page, taking no room, so neither the page nor the panel moves.
- **`SidebarAddressField`**: Arc's URL field as measured: 36 pt tall, 8 pt in from the sidebar's edges, showing the page's host; pinned extensions that fit beside the host, copy link and Site Controls at its end while the pointer is in the sidebar, or while Site Controls or a permission prompt hangs from it.
- **`SidebarAddressField.body`**, at `Button {`: As Arc: the URL opens the command bar over it to edit it, rather than being edited in place. As seen in Arc: under the prompt of a split's empty pane it is a new tab's bar.
- **`SidebarAddressField.body`**, at `AddressFieldLabel(`: While the Create a Space panel is in, the field shows its Space's, whose page it goes with. As seen in Arc: the prompt while a split's empty pane waits for the command bar.
- **`SidebarAddressField.body`**, at `HStack(spacing: 0) {`: As Arc's `CommandBarPlaceholderButtonsView`: 28 pt buttons, radius 9.
- **`SidebarAddressField.body`**, at `Button {`: As seen in Arc: in a split, Share Split View… takes Site Controls' place, which the focused pane's bar has. Ody has no sharing, so it is off; the permission prompt still hangs from here, as Arc's does.
- **`AddressFieldLabel`**: The host or the search prompt. Ody's own, by the author's decision, after open-arch: any change, a tab's or a Space's, cross-fades in place, the new text sliding in from where the old one started.
- **`AddressFieldLabel.promptShift`**: How far the prompt's text sits right of the host's: the magnifier's 6 pt inset, 24 pt and 3 pt gap, less 12.
- **`NavigationButtons.developerReload`**: As Arc on a Developer Mode page: reload does what its menu's tick names, kept for the app under Arc's key, and a chevron beside it opens the menu.
- **`NavigationButtons.body`**, at `button(`: Ody's own: while loading, the tooltip names the stop the button does.
- **`NavigationButtons.button`**: The tooltip goes outside `disabled`, which would stop its hover: Arc's greyed Back still shows its own.
- **`ChromeButtonStyle`**: The theme's icon colours. With `showsHover`, as the author's recording of Arc's sidebar header shows: GrayA4 over the whole button while it is enabled and under the pointer. The pressed fill is Ody's own.

### Space pages

From `App/SidebarPagingContainerView.swift`, split into that file and `App/{SidebarSpacePage,SpaceNameRow,SidebarPageRows,PagedHover,SidebarTray}.swift`.

- **`SidebarPagingContainerView`**: Arc's paging container in the sidebar: a page per Space side by side, each the sidebar's width, scrolled by the window's pager and cut at the sidebar's edges. The header above it and the dock below stay where they are. A profile's Favorites sit over the pages of its Spaces: they stay put while the swipe is between two of them and slide with the page when it leaves them, as Arc's app tray does. As in Arc's layout, a profile's Spaces count as one run only where they are neighbours.
- **`SidebarPagingContainerView.body`**, at `let below: CGFloat = layout.addressFieldShift != nil && !showsToolbar ? …`: The URL field takes no room while the panel comes or goes, so the Space's page keeps its place below it.
- **`SidebarPagingContainerView.body`**, at `let pages = layout.sidebarPages.map { page -> SidebarSpace? in`: The Create a Space page has no Space, and breaks a profile's run of Spaces as another profile's would.
- **`SidebarPagingContainerView.body`**, at `let global = model.sidebarContext == .global`: A window with a sidebar of its own has no Favorites, as Arc's.
- **`SidebarPagingContainerView.body`**, at `if let creation = model.spaceCreation, let index = model.spaceCreationIn…`: While it fades in, the panel is over the window's Space's page rather than at its own.
- **`SidebarSpacePage`**: A Space's page: its name, its pinned tabs and folders, the divider, New Tab and its Today tabs, with its own scroll position.
- **`SidebarSpacePage.body`**, at `let global = model.sidebarContext == .global`: As seen in Arc: a window's own sidebar has no pinned section, so no divider.
- **`SidebarSpacePage.body`**, at `VStack(spacing: 1) {`: Not lazy: a drag reads every row's frame and the section boundary, scrolled out of view or not.
- **`SidebarSpacePage.body`**, at `TabRow(model: model, layout: layout, tab: tab, spaceID: space.id, depth:…`: As measured on Arc: collapsing takes the pinned rows away at once, and expanding fades them in where they go.
- **`SidebarSpacePage.body`**, at `.animation(`: As measured on Arc: the rows below a collapsing pinned section spring up, and down as it expands.
- **`SidebarSpacePage.body`**, at `.animation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.12), value: item…`: As measured on Arc: an archived row fades where it is while the rows below close up.
- **`SidebarSpacePage.body`**, at `.background { SpaceScroller(hidesWhilePaging: hidesScrollIndicators) }`: Ody's own: hide the scrollbar while paging between Spaces or into the Library.
- **`SidebarSpacePage.body`**, at `.onChange(of: model.sidebarReveals) {`: As seen in Arc: only as far as the row's edge, and not at all for a row in view.
- **`SidebarSpacePage.body`**, at `.spaceContextMenu(`: As Arc's: the list's empty space and its rows without a menu of their own give the Space's.
- **`ScrollToBottomButton.body`**, at `.scaleEffect(hovering ? 30.0 / 28 : 1)`: Arc's 28 pt button briefly reaches 31 pt before settling at 30 pt.
- **`SpaceNameRow`**: Arc's `SidebarSectionHeaderView`: the Space's name, a hover card after a moment and the "⋯" with the Space's menu. As Arc's, a click folds the Space's pinned tabs away or back, with a chevron in the icon's place on hover and while folded; a Space with no pinned tabs has no chevron, and a click renames it there.
- **`SpaceNameRow.body`**, at `SpaceIconGlyph(icon: icon)`: As measured on Arc: in the Space's `maxContrastColor`, the name starting where titles do.
- **`SpaceNameRow.body`**, at `.popover(`: As Arc's, which hangs it from the header's icon view.
- **`SpaceNameRow.body`**, at `.task(id: [over, holdsHover]) {`: As measured on Arc: the hover shows ≈ 135 ms after the pointer arrives, and goes at once.
- **`ProfileIndicatorView`**: Arc's profile indicator, where a window with a sidebar of its own has its Space's name: the profile's icon and name in a pill, or in an incognito window "Incognito" with Clear beside it while it has tabs. Ody has no profile icons yet, so the icon is the one the Spaces cards give a profile.
- **`ProfileIndicatorView.body`**, at `MoveToMainWindowButton(model: model)`: Arc's `moveToMainWindow` accessory, in Clear's slot while there are tabs; shown on hover, as seen.
- **`MoveToMainWindowButton`**: Arc's `presentMoveAllTabsMenu:`: the global Spaces, with no New Space…, at the pointer.
- **`ClearDivider`**: Arc's `UnpinnedSectionDividerCellView`: its arrow and tooltip say whether Clear takes the selected tab too.
- **`ClearDivider.body`**, at `let clearsAll = inCard || model.clearsAllTabs(in: spaceID)`: As Arc's: a card's arrow always shows, though its Clear keeps the window's selected row too.
- **`NewTabRow`**: Arc's `NewTabCellView`: a row above the Today tabs, drawn as the selected card while the bar makes a new tab.

### Dragging

From `SidebarDrag.swift`, which is gone. Members are named as they stood there. The session is `Features/Sidebar/macOS/SidebarDrag.swift` with `+Lifecycle`, `+Targets`, `+Panes` and `+Edges`, the overlay is `SidebarDragLayer.swift` and `SidebarDragPreview.swift`, and `Target`'s fields are now the cases of `DropPlacement`: `parentID` and `index` are `.list`, `dropFolderID` is `.into`, `combine` is `.join` and `dockSpaceID` is the target's `dock`.

- **`SidebarDrag`**: Arc's sidebar drag as measured: past 4 pt a translucent copy of the row or tile follows the pointer while the rows stay put, a drop line marks the gap in the list, and over the Favorites the grid opens a slot and the copy turns into a tile. Arc runs it on AppKit's drag session over its outline and collection views; Ody draws it in SwiftUI, after open-arch, so the copy can morph and the grid can reflow under it.
- **`Target.parentID`**: Container (root or folder) receiving the drop, nil for Favorites.
- **`Target.index`**: Among `parentID`'s children (or among Favorites without the lifted tile).
- **`Target.dropFolderID`**: Folder being hovered directly onto (tilts icon open, fills `maxContrast @ 0.5`, appends on drop).
- **`Target.combine`**: The row whose middle the tab is held on, which it would make a split with or join, last when held on the row's right half.
- **`Target.dockSpaceID`**: The Space whose icon in the switcher the item is held on.
- **`SidebarDrag.grid`**: The current Space's Favorites with their insets, and the slot they open.
- **`SidebarDrag.pageArea`**: Where the window's page or panes are.
- **`SidebarDrag.dockItems`**: The Space switcher's icons.
- **`SidebarDrag.entry`**: A tab, folder, or a split's cell or tile, which moves whole.
- **`SidebarDrag.memberIDs`**: The multi-selection the dragged row is in, in the sidebar's order, which moves with it.
- **`SidebarDrag.stack`**: As seen in Arc's stack: the selected tab in front when it is a member, else the dragged row.
- **`SidebarDrag.isLinkDrag`**: A link dragged in from a page.
- **`SidebarDrag.morph`**: 0 a row, 1 a tile.
- **`SidebarDrag.pageCard`**: 0 the row or tile, 1 Arc's page card, shown while the tab is over a place on the page.
- **`SidebarDrag.previousTabID`**: The tab the window showed before the press selected the dragged one.
- **`SidebarDrag.edgePaging`**: Arc's `TablistEdgeDragController`: the side the drag is held on, where it was last, and its timer.
- **`SidebarDrag.dockHover`**: Arc's `DraggingTimerState`, the same for an icon of the Space switcher.
- **`SidebarDrag.overOwnPage`**: LIKELY as Arc's, whose drag image is the card all the way across the page in the author's recording: the tab is over its own page, where its middle proposes nothing.
- **`SidebarDrag.heldInsert`**: The insert shown, which holds while the pointer is over its slot.
- **`SidebarDrag.hapticSlots`**: As Arc's `dropHapticSubject`s, one per Space's list and grid: the last slot each was sent, kept across drags.
- **`SidebarDrag.combineCandidate`**: The row under the pointer's middle band, and since when.
- **`SidebarDrag`**, at `if grid.width > 0, grid.height == 0, model.sidebarContext == .global,`: Arc reopens a dismissed tray when a dragged tab reaches the URL field and keeps it open for that drag.
- **`SidebarDrag.updateLink`**: As seen in Arc: a link dragged from a page over the list shows the line, and over a split's cell joins it.
- **`SidebarDrag`**, at `@discardableResult`: Where the link was let go.
- **`SidebarDrag.retarget`**, at `let card: CGFloat = dropTarget != nil || next == nil && overOwnPage ? 1 …`: As measured on Arc at 120 fps: the drag image turns into the card over about 0.27 s.
- **`SidebarDrag.tick`**: As Arc: a tick when an insertion slot differs from the last one, which counts even with haptics off; a drop onto a row sends nothing.
- **`SidebarDrag.finish`**: Over a place, the item moves there at once and the copy glides onto it; elsewhere it glides back.
- **`SidebarDrag.finish`**, at `model.clearMultiSelection()`: As seen in Arc: a drag ends the multi-selection however it ends.
- **`SidebarDrag.finish`**, at `var transaction = Transaction()`: As measured on Arc: a drop lays the panes out at once.
- **`SidebarDrag.finish`**, at `if let spaceID = target?.dockSpaceID, spaceID != model.selectedSpaceID {`: Ody's own: a tab dropped anywhere else is the selected one, as before it was dragged over the page. As seen in Arc, not once the drag has paged to another Space, which stays shown as it is.
- **`SidebarDrag.finish`**, at `showPrevious(model: model)`: A release on an icon before its hover fires leaves the Space as the hover would.
- **`SidebarDrag.finish`**, at `model.favorite(`: The grid's index leaves the tile out; the tree counts it where it was. A split's tab takes its split.
- **`SidebarDrag.finish`**, at `for _ in 0..<(target.map { $0.section != .favorites && $0.dropFolderID =…`: The row's new frame comes with the layout after the move; a row that stays put reports none.
- **`SidebarDrag.splitViewDropTarget`**: Arc's page drop. Over the page the window shows what it showed before the press, as Arc's does once the drag begins. An edge of a pane inserts there and the rest of it replaces its tab. As measured on Arc: on a lone page the outer 40 % at the sides, 50 pt at the top and 40 pt at the bottom; in a split a pane's outer 80 pt on either side, LIKELY a third of the pane where that is less, and 50 pt at the ends of a stacked one. Over a shown insert's slot, the gap beside it included, Arc's slot classifier decides instead. A pinned tab or a Favorite goes in as itself and a copy keeps its place, LIKELY as by Arc's other ways in. As Arc's: the tab the window shows alone takes its own page's edges, for Add Split View, and no middle.
- **`SidebarDrag.splitViewDropTarget`**, at `guard let entry, memberIDs.isEmpty, pageArea.contains(point), !sidebarAr…`: As seen in Arc: several rows over the page show no drop, and nothing does on the strip beside the sidebar. LIKELY as Arc's, whose sidebar is above the page: nor does the part of the page a floating sidebar covers.
- **`SidebarDrag.splitViewDropTarget`**, at `guard let anchorID = model.selectedTabID else {`: As seen in Arc: a Space paged to with nothing selected outlines its whole card.
- **`SidebarDrag.pagingOffset`**: Arc's `PagingDragBuffer` and its edge controller's bands: 80 pt before the sidebar and 20 pt into it for the Space before, 20 pt at its other edge and 30 pt past it for the next. Arc puts a panel over each outer strip for an AppKit drag to reach; the gesture's location needs none.
- **`SidebarDrag.trackPagingEdge`**: Arc's `TablistEdgeDragController`: a drag held within 3 pt in a band pages to the Space on that side, with no wrap. Its 0.35 s timer starts again from AppKit's periodic drag updates, which a gesture has none of: as measured there, the first page comes about 0.45 s after the pointer stops and the next 1.06 s apart. As Arc's, it fires only with a button down.
- **`SidebarDrag.trackDockHover`**: Arc's dock timer: an item held within 2 pt on an icon for 0.1 s switches to its Space.
- **`SidebarDrag.page`**: As seen in Arc: the Space left shows what it showed before the press, the page is the new Space's at once and the sidebar slides.
- **`SidebarDrag.page`**, at `try? await Task.sleep(for: .milliseconds(300))`: The rows of the Space paged to report their frames as its page slides in.
- **`SidebarDrag.slotEdge`**: Arc's slot classifier, for a lone page's slot: it holds, but a tenth of it, up to 100 pt, at either end across the slot's axis moves it there, except within 100 pt more of the slot's own outer edge. A split's slot holds anywhere.
- **`SidebarDrag.pageCardSize`**: As measured on Arc: the card is the pane one more pane would make, scaled to 249 pt for the page's height, so 176 pt wide over a lone page and 70 over a full split. A stacked split's is Ody's own, at the same scale.
- **`SidebarDrag.target`**: The pointer picks the place, as AppKit's drag destinations do: among the Favorites the slot under it, in the list a folder's body or the gap between the rows around it (indented 16 pt per nesting level).
- **`SidebarDrag.target`**, at `guard entry != nil || isLinkDrag, let list = lists[model.selectedSpaceID…`: As seen in Arc: no line on the strips outside the sidebar, where a Space's page passes as it slides.
- **`SidebarDrag.target`**, at `if !isLinkDrag, let spaceID = dockItems.first(where: { $0.value.contains…`: As seen in Arc: an icon of the Space switcher takes the item to the top of its Space's list. A folder, which Today doesn't take, has no drop there: Arc's wasn't tried.
- **`SidebarDrag.target`**, at `guard let entry, !draggingFolder else { return nil }`: A link dropped on the Favorites wasn't tried in Arc; folders are pinned-section only.
- **`SidebarDrag.target`**, at `guard !draggingFolder, let unpinnedRootID = model.state.space(model.sele…`: As Arc's `SidebarData.item(_:canHaveContext:)`: folders cannot move to Today.
- **`SidebarDrag.target`**, at `let last = point.x > rows[combine]?.rect.midX ?? .infinity`: As measured on Arc: the row's middle decides, for a tab's row as for a split's cell.
- **`SidebarDrag`**, at `if point.y >= list.header.minY, point.y < list.header.maxY {`: Arc highlights the full Space row and inserts at the root's first position.
- **`SidebarDrag`**, at `for row in pinnedRows where row.entry.folder != nil {`: Drop directly onto a folder's middle band: tilts its icon open and fills `maxContrast @ 0.5`.
- **`SidebarDrag`**, at `if let below, let collapsed = outermostCollapsed(below.id),`: Do not splice a drop line inside a collapsed (peeked) folder's branch.
- **`SidebarDrag.combineTarget`**: As measured on Arc: a tab held on the middle half of another row for 0.2 s from entering it would make a split with it, or join its split, and on a row's edges the line comes back. A split's cell takes a dragged split nowhere, and a link only into a split: Arc's link held on a plain row goes into its tab's item, out of sight, so Ody's opens at the line.
- **`SidebarDragLayer`**: Over the window, so the copy passes over the page's edge as Arc's does.
- **`SidebarDragLayer.body`**, at `if let entry = drag.entry {`: As seen in Arc: the copy stays over a row's preview of the split it would make.
- **`SidebarDragLayer.body`**, at `let shown = Array(drag.stack.prefix(3).enumerated())`: As seen in Arc: AppKit's stack, up to three rows each 6 pt down and right, the count at its corner.
- **`SidebarDropLine`**: Arc's drop line: 2 pt with an 8 pt ring at its leading end, in the Space's `maxContrastColor`, which Arc's tab list takes as its `dropHighlightColor` on every palette change.
- **`SidebarDragPreview`**: The lifted copy: the selected row's card or the selected tile, laid out from `morph` so SwiftUI animates the whole turn between them. A split's copy carries its tabs' favicons, from their places in its cell to theirs in its tile.
- **`SidebarDragPreview.body`**, at `let cardAnchor = CGPoint(`: As measured on Arc: the card keeps the pointer where it held the row, relatively.
- **`SidebarDragPreview.body`**, at `let fill = 1 - c * c * c`: As measured on Arc: the copy stays solid as it turns into the card, its fill going to the card's black while its contents change over.
- **`SidebarDragPreview.body`**, at `let count = CGFloat(tabs.count)`: As measured on Arc: the cell as it is selected and under the pointer, each tab's card with its ✕, 4 pt in and 8.5 pt apart; as the tile, its parts.
- **`SidebarDragPreview.body`**, at `.opacity({ if case .splitView = entry { 0.9 } else { 0.7 + 0.3 * c } }()…`: As measured on Arc: a split's copy at 0.9, and the page card black at 0.9 over the page.
- **`SidebarDragPreview.body`**, at `Text("\(count)")`: Arc's red 18 pt badge, on the stack's corner rather than left of it as Arc's, which the window would cut off: Ody's drag is drawn in the window, Arc's in a screen-wide one.
- **`SidebarDragPreview.pageCardContent`**: Arc's card over the page, as measured: black at 0.9, the 16 pt favicon centred 42 % down and the title in bold white centred 56 % down.
- **`TabReorderingHaptics`**: Arc's key, stored as the PiP one is: absent means on.

### The split row

From `SidebarUI/SplitViewCellView.swift`, which is gone. The row is `Features/Sidebar/macOS/SplitRowView.swift` with `SplitRowParts.swift`, and its menu, `SplitViewMoveMenu` included, is `SplitRowMenu.swift`.

- **`SplitViewCellView`**: Arc's `SplitViewCellView` as measured: a tab row's card with a 28 pt card for each of the split's tabs, 4 pt in and 8.5 pt apart, a hairline between them while the split isn't selected. Under the pointer the cell has one ✕, its tabs making room for it, or on the selected split a ✕ on each tab's card, none of them lit. A split with a title shows a 16 pt badge with its count where a row's favicon is and the title where a row's is, in place of its tabs. A press selects the split with the pane the window focused in it last, and on the selected split the tab pressed.
- **`SplitViewCellView.body`**, at `if renaming || title != nil || icon != nil {`: As seen in Arc: a split with a title or an icon is drawn as a row, the icon or a count badge where a row's favicon is and the title, "N Tabs" without one, where a row's is.
- **`SplitViewCellView.body`**, at `InlineRenameField(layout: layout, text: name) { value in`: As seen in Arc: the field starts with the split's count, all selected.
- **`SplitViewCellView.body`**, at `theme.separator.frame(width: 0.5, height: 16).frame(width: 8.5).opacity(…`: Arc's `ChildItem.separatorHeight`.
- **`SplitViewCellView.body`**, at `card.fill(`: As seen in Arc: a tab held on the cell to join the split lights it.
- **`SplitViewCellView.body`**, at `.padding(.horizontal, 1.5)`: As measured on Arc: the split's card is 1.5 pt narrower at each side than a tab's.
- **`SplitViewCellView.body`**, at `.gesture(`: As seen in Arc: a press anywhere on the cell drags the split whole. It selects a split that isn't selected, and on the selected one focuses the tab pressed. The split stays selected through the drag, so it never drops on its own page.
- **`SplitViewCellView.body`**, at `if hovering, !selected || pinned {`: As seen in Arc: the ✕ of a split that isn't selected closes all its tabs, and a selected pinned split has one "—" that unloads its pages, as a pinned tab's.
- **`SplitViewCellView.body`**, at `SpaceIconPicker(selection: icon) { model.setSplitViewIcon(splitID, to: $…`: Ody's own: the Space icon picker. Arc's has its Ionicons and every emoji; a pick applies at once and the picker stays, as Arc's does.
- **`SplitViewCellView.body`**, at `Button("Change Icon…") { Task { pickingIcon = true } }`: As seen in Arc: the picker hangs below the cell, its arrow at the first tab's favicon.
- **`ChildItem`**: Arc's `SplitViewItem.ChildItem`: 28 pt high, its title gone under Arc's 20 pt of room for it, and with the ✕ of the selected split under the pointer, beside the title while there is room, as two panes' have and three panes' don't. Its tooltip is its tab's title.
- **`ChildItem.body`**, at `.background { if isSelected { card.fill(theme.isDark ? .white.opacity(0.…`: As measured on Arc: white 7 % over the selected card in dark, black 8 % in light.
- **`SplitViewCombinePreview`**: As seen in Arc: the row a tab is held on, drawn as the split the drop would make, with one ✕: the row's tab keeps its card, and the held tabs' places are lit and empty, before it from the row's left half and after it from its right half. The held copy stays over them. The lit cards' fill is LIKELY the selected card's: Arc's lay under the copy in every capture.
- **`SplitViewMoveMenu`**: Arc's Move to ▸ on a split: every Space in the dock's order, then New Space….
- **`SplitViewCountBadge`**: A titled split's count where a row's favicon is, LIKELY in the focus outline's colour: #2932E5 and #2229DD were measured on the default theme.

### The folder row

From `SidebarUI/FolderRowView.swift`, now `Features/Sidebar/macOS/FolderRowView.swift`.

- **`FolderRowView`**: Arc's `ListHeaderCellView`: a 40 pt row with a 36 pt card indented 16 pt per nesting level, `FolderIcon` in the 24 pt icon slot, 14 pt semibold title, and `maxContrast @ 0.5` drop-on feedback.
- **`FolderRowView.iconState`**: Arc's `ListHeaderCellView` icon-state rule (`0x1003f3eb8`).
- **`FolderRowView.cancelRename`**, at `if folder.title.isEmpty { model.renameFolder(folder.id, to: "") }`: A newly created inline folder with no title yet falls back to "Untitled" on cancel, as Arc's `readableTitle`.

### Previews and the folder menu

`Features/SidebarPreviews/macOS/SidebarPreviewAnchor.swift` and `App/WindowLayoutController.swift` keep the first two. The folder menu was `ContextMenus/FolderContextMenu.swift` and is `Features/Sidebar/macOS/FolderRowMenu.swift`.

- **`SidebarPreviewAnchor.body`**: Ody uses the same deliberate hover for a folder, pinned row and Favorite.
- **`WindowLayoutController.tabPreviewMaxHeight`**: Arc's StandardPreviewConfiguration.contentHeight: the list grows to it, then scrolls.
- **`FolderRowMenu.make` copy links**: As Arc's builder reads: left out of an empty folder's menu.
- **`FolderRowMenu.move`**: As Arc's builder reads: the tabs' submenu.

### The Library's Spaces page

From `App/SpaceManagementSpacesPage.swift`, which keeps these members. Its cards draw the same rows.

- **`SpaceManagementSpacesPage`**: Arc's Spaces page of the Library: a card for each Space in a row that scrolls sideways, 24 pt apart and 24 pt in, each 240 pt wide and 96 pt shorter than the row, then the item that adds a Space. A row that fits is centred. As seen in Arc, a window with a sidebar of its own has only its own Space's card.
- **`SpaceManagementSpacesPage.contentWidth`**: What the page asks of the Library's width for a count of Spaces, as Arc's: the cards, the item that adds one, and room for the rail.
- **`SpaceManagementSpacesPage.progress`**: The Library's progress into the window, to 1, and what the page card keeps clear at its start among the Spaces: the gap between the Library and the card on the way is that much of what is left.
- **`SpaceManagementSpacesPage.body`**, at `ScrollTracking(offset: scroll) { offset in`: Only the open Library's scrolling counts: resizing the scroll view on the way in or out moves it too, and the cut must hold still.
- **`SpaceManagementSpacesPage.body`**, at `.frame(width: viewport.clip + viewport.travel)`: The scroll view reaches left by what the row is moved, so the row keeps its place in it.
- **`SpaceManagementSpacesPage.shift`**: How far a card stands aside for the slot the dragged one would drop into.
- **`ScrollTracking`**: The row's scroll view, read from AppKit: SwiftUI doesn't lay the row out again as it scrolls, so a geometry reader in it keeps the offset it was laid out at. It starts the scroll view at `offset`, where the window last left the row, as Arc's Library keeps it.
- **`SpaceManagementDrag`**: Ody's own, by the author's decision, after open-arch: the card itself lifts and follows the pointer, the others stand aside for the slot it would drop into, and it springs into that slot. Arc's is an AppKit drag session: the card leaves its slot open and a copy of it follows the pointer (arc-spaces-card-drag-static.md).
- **`SpaceManagementViewport`**: Where the row of cards is cut while the Library comes in or leaves. Ody's own, by the author's decision, after open-arch's `SpaceOverviewViewport`: Arc cuts the row at the Library's own edge all the way, mid-card and short of the page card. Here the cut follows the page card's edge, and the one card the settled edge will cut is moved in whole and slides under the edge as the Library settles. A settled edge in a gap moves nothing, and the item that adds a Space, once in view, leaves with the cards. At rest the row is cut at the page card, as Arc's.
- **`SpaceManagementViewport.travel`**: How far the row is moved toward the Library's start, and where it is cut.
- **`SpaceManagementCollectionViewItem`**: Arc's card: the Space's sidebar under its name, with 12 pt corners and Arc's shadow. Arc's holds the Space's live sidebar view. Ody's own until rows are shared with it: a row here only goes to its tab.
- **`SpaceManagementCollectionViewItem.body`**, at `ProfileIndicatorView(model: model, space: space)`: As measured on Arc: the pill 15 pt and the rows 45 pt below the card's top. Ody's own: Move to… shows under the pointer here, where Arc's card only keeps it as the sidebar's header left it.
- **`SpaceManagementCollectionViewItem.body`**, at `if global, !unpinned.isEmpty {`: As Arc's card: Clear shows without the pointer over it. None for a window's own Space.
- **`SpaceManagementCollectionViewItem.body`**, at `.background {`: As Arc's card, which is the Space's sidebar: the editor hangs from it as from the window's.
- **`SpaceManagementCollectionViewItem.body`**, at `.background {`: As Arc's: under the card, a `ShadowView` filled with its `EaselBackground`.
- **`SpaceManagementCollectionViewItem.footer`**: Arc's `SpaceControlsView`: the handle and "⋯", 28 pt each with GrayA4 under the pointer.
- **`SpaceManagementCollectionViewItem.footer`**, at `isPickingIcon = true`: Ody's own: where Arc's card shows the picker is unknown, so the header's opens.
- **`SpaceManagementCollectionViewItem.footer`**, at `.foregroundStyle(isDark ? Color.white.opacity(0.55) : .black.opacity(0.5…`: As measured on Arc over three themes.
- **`SpaceManagementDraggerView`**: Arc's `SpaceManagementDrggerView`: the open hand over it, as Arc's cursor rect.
- **`SpaceManagementAddSpaceView`**: Arc's item after the last card: a 30 pt `CircularProgressView` with a plus in a 48 pt square, activated under the pointer.

### Sidebar views and native code

From `App/FloatingSidebarBackgroundView.swift`, now `Features/Sidebar/macOS/FloatingSidebarBackgroundView.swift`.

- **`FloatingSidebarBackgroundView`**: Arc's container for a hidden sidebar that floats over the page, around the one sidebar view the docked mode shows: 5 pt in from the window's left, top and bottom, a white rim at 30% and a soft shadow. Docking it morphs the same view back, so the page never shows through in between. Ody's own, by the author's decision, as open-arch: its background is the window's own, cut out where it sits, where Arc's is the theme over a blur of the page, so the sidebar's colour doesn't change as it docks or floats.
- **`FloatingSidebarBackgroundView.cornerRadius`**: Arc's code: 12 pt from macOS 26, 8 pt before.
- **`FloatingSidebarBackgroundView.isPanel`**: Still a panel while docking, as open-arch: the background stays under the sidebar until the page has slid out from under it, while the shape goes with `isFloating`.
- **`FloatingSidebarBackgroundView.inset`**, at `.background {`: The background, rim and shadow are gone while docked rather than clear: under a docked sidebar that fades or shrinks they would show.
- **`FloatingSidebarBackgroundView.inset`**, at `WindowSurface(`: Switched at once, as open-arch: it matches the window's where it sits, and half faded the page sliding under it would show.
- **`FloatingSidebarBackgroundView.inset`**, at `.background {`: Fitted to Arc's `CellDropShadow` as captured over a white page. Cut out under the panel, whose blur would pick it up.

From `SidebarUI/FolderPreviewView.swift`, now `Features/Sidebar/macOS/FolderPreviewView.swift`.

- **`FolderPreviewView.results`**, at `return model.state.tree.tabs(under: folder.id)`: Ody searches descendants and uses sidebar order to break ties in visit time.
- **`FolderPreviewSearchField`**: AppKit's field editor consumes the arrow keys before SwiftUI receives them.

From `SidebarUI/SidebarMultiSelection.swift`, now `Features/Sidebar/macOS/SidebarMultiSelection.swift`.

- **`SidebarMultiSelection`**: Arc's `multiSelectedItems`, which its tab list keeps as AppKit's outline view does: the rows ⌘-clicked, and the last ⇧-click's range from the anchor, besides the window's selected tab. The window's own, not saved.
- **`SidebarMultiSelection.anchorID`**: The last row ⌘-clicked in, where a ⇧-click's range starts; else it starts at the selected tab.
- **`SidebarMultiSelection.select`**: As AppKit's: a ⇧-click's range takes the place of the last one, and the rows ⌘-clicked stay.

From `App/SidebarPlusMenu.swift`, now `Features/Sidebar/macOS/SidebarPlusMenu.swift`.

- **`SidebarPlusButton`**: Arc's dock "+": its menu above it, and the plus turns into ✕ while it is open. Its rows are Arc's in Arc's order; what Ody doesn't have yet is listed disabled.
- **`SidebarPlusButton.body`**, at `Image(systemName: isOpen ? "xmark" : "plus")`: As measured on Arc: a 14 pt glyph in a 32 pt button, in the header's grey.
- **`SidebarPlusButton.body`**, at `.allowsHitTesting(!isOpen)`: The click that closes the menu is not one that opens it.
- **`SidebarPlusButton.body`**, at `.overlay(alignment: .topTrailing) {`: As measured on Arc: the menu's right edge is the button's, and it has no arrow of AppKit's.
- **`SidebarPlusMenu`**: As measured on Arc 1.174, light and dark: 210 pt wide with 40 pt rows, in the palette the app's appearance picks from the window's theme, whatever the theme's content is. The card is its `backgroundExtra`, the chosen row and the dividers its `hover`, the shortcuts its `subtitle`; the rest is black or white, and grey when disabled.
- **`SidebarPlusMenu.highlighted`**: As Arc's: New Tab is highlighted until the pointer picks another row.
- **`SidebarPlusMenu.item`**, at `.allowsHitTesting(enabled)`: Not `disabled`, which would dim the grey again.

From `App/SidebarResizeState.swift`, now `Features/Sidebar/macOS/SidebarResizeState.swift`.

- **`SidebarResizeState`**: Arc's state of a drag on the sidebar's edge, with its limits: 164 to 500 pt, hidden below 82 pt, and a snap to the 228 pt a double-click resets to. The 14 pt band, the 50 pt/s and the 0.5 s are Arc's; that a slow drag inside the band snaps, with a tap at most that often, is Ody's reading of them.
- **`SidebarResizeState.width`**: The width a drag asks for, or nil for a docked sidebar dragged narrow enough to hide.
- **`SidebarResizeRegion`**: Arc's resize region: 8 pt across the sidebar's trailing edge, 11 pt short of the window's top and bottom.

### Sidebar legacy adapters

From `ContextMenus/TabContextMenu.swift`, now `LegacyBoundary/Sidebar/LegacyTabMenu.swift`.

- **`TabContextMenu`**: Arc's tab menu (`SidebarMenu+TabContextMenu`) for one tab: a row, pinned or not, in a folder or not, or a Favorite's tile; or, as Arc's `menu(clickedItem:)`, for every selected row when the row clicked is one of them. AppKit's, as Arc's is: a SwiftUI menu can't show a submenu disabled.
- **`TabContextMenu.rename`**: A row's inline field; a Favorite's tile has the dialog instead.
- **`TabContextMenu.copy`**, at `model.select(tab.id)`: As Arc's: the Favorite is selected first, then asked about.
- **`TabContextMenu.audio`**: As Arc's: on while the page plays sound or is muted, never without a page.
- **`TabContextMenu.make`**, at `if model.sidebarContext != .incognito, let scheme = model.pages[tab.id]?.url?.scheme,`: Arc's opens Boosts, which Ody doesn't have. As seen in Arc, an incognito window has none.
- **`TabContextMenu.make`**, at `if model.sidebarContext != .incognito { menu.addItem(move([tab.id], favorite: favori …`: As seen in Arc, an incognito window has none.
- **`TabContextMenu.make`**: As seen in Arc for several rows: no one-item entries, Change Icon… off, New Folder with N Items under Move to, and the last group by kind. Share N Items… (Arc's sharing service) is left out, as Ody's own.
- **`TabContextMenu.pinned`**, at `if pinned.isEmpty {`: As Arc's: below and above are for one tab.
- **`TabContextMenu.typedURL`**: Ody's own: an address typed without a scheme is taken as https.
- **`TabContextMenu.move`**: Every global Space, the tab's own ticked, then New Space…, which does nothing in a Blank Window as Arc's `showSpaceCreationFlow` there; for a Favorite, as Arc's, a Profile submenu of every profile with a Space, its own ticked.
- **`TabContextMenu.removal`**: Arc's `CloseSidebarItemConstants`: a Favorite closes while shown and is removed, a pin is removed, which archives it, and a Today tab is archived.
- **`TabContextMenu.archiveOtherTabs`**: Arc's ⌥ alternate of Archive Tab(s), for Today tabs only.
- **`SharingServiceList`**: Arc's list of services, which AppKit has deprecated for its own Share item, reached without the warning.
- **`NSMenu.sharing`**: Arc's `ShareMenu`: the system's sharing services for the address without its trackers, each with its own title and image, and no "More…".
- **`NSMenuItem.alternate`**: As Arc's generator: shown in place of the item before it while ⌥ is held.
