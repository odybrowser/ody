# Little Ody

Little Ody is Arc's Little Arc: a small window for one link or a quick search,
apart from the Spaces. It is a window style of the ordinary window, as in Arc,
with a sidebar container of its own that holds its pages and never shows.

## Opening one

- **File ▸ New Little Ody Window** (⌥⌘N) opens the command bar alone, 490 × 329
  at the top right of the pointer's screen. Return grows that window into the
  page window about the bar's centre; Escape closes it, and so does losing the
  keyboard to any other window or app, as in Arc.
- The same shortcut works **from any app** while Settings ▸ Links ▸ "Open Little
  Ody when I press ⌥⌘N in any app" is on. It is a Carbon hot key, as Arc's, and
  follows the shortcut New Little Ody Window has in Settings ▸ Shortcuts.
- **Open Link in Little Ody** in the page's link menu, fourth as in Arc.
- **⌘⌥-click** on a link, while its switch in Settings ▸ Links is on. With the
  switch off the click opens a split, as in Arc.
- **Links from other apps**, while "Links from other apps open in Little Ody" is
  on, which is Arc's default. A route in Air Traffic Control wins over the
  switch, and a route or the default can name Little Ody itself. A page
  continued from an iPhone or iPad with Handoff counts as such a link.
- **A link in a page, or an address typed into a tab,** that a route sends to
  Little Ody, as in Arc.

A window opened on a link is the last Little window's size (1185 × 832 until one
has been moved or resized) and sits 30 pt right and down of the newest other
Little window, or about the pointer when there is none, always 20 pt inside the
screen. The frame is saved when a page window is moved or its resize ends.

A link's window opens and closes as Arc's does. It first covers its whole
screen, clear and without a shadow, while its card grows out of a 20 pt
rectangle at the pointer on Peek's expansion spring, so the card is never cut
to the frame it ends in; then the window takes that frame. Closing it, by ⌘W,
the red button or Open in, covers the screen again, floats the window if it is
key, and sends the card back towards the point it came from on the collapse
spring, fading on the way. A click that misses the card meanwhile is kept, not
passed to the window behind. With Reduce Motion the card fades where it is. A
window from the menu or the hot key does neither: it is at its frame at once
and just goes.

## Showing one

Every Little window is shown the way Arc shows one. If a window covers the
screen it opens on, another app's in full screen or one of Ody's own, the
Little window is a panel on that Space that doesn't activate Ody: the other app
stays in front with its menus, and the bar still takes typing. Anywhere else
it is an ordinary window and Ody comes forward a turn later. Either way it
comes to the Space in view, and as it takes the keyboard it is above every
app's windows for a moment before settling at the normal level. Entering full
screen makes it an ordinary window again, and it stays one afterwards.

A link goes into an open Little window instead of a new one only when that
window was opened on the very same address, still shows a page of that host and
that page can't go back. It becomes a new page in front.

The profile is the one of the last key window that is neither incognito nor
Little. A link from another app opens in the profile its host was last
switched to in a Little window.

The Dock menu has Arc's rows above the ones macOS adds: New Window, New
Incognito Window unless incognito is disabled, Show Little Ody Windows and Close
Little Ody Windows. The last two are enabled while a Little window is open. Show
brings each one forward the way an open one is shown, on the main screen. A
Little window's own title is its page's; only its Window menu item, which the
Dock lists too, reads "Little Ody — title", as Arc's does.

## The window

A 47 pt bar over the page, in the default theme whatever the profile, as Arc's:
close and minimize, a green button that moves the page out as Open in does, back
when the page can go back, the URL field with the profile chip and Copy URL, and
**Open in ‹Space›** with a chevron. The field opens the command bar, which is
narrower here and offers no tabs. Full screen is ⌃⌘F or a page's own video.

Pages stay inside: `target=_blank`, `window.open`, ⇧⌘-click and ⌘T add a page
in front, and ⌃⇥ switches between the window's pages. ⌘-click and middle click
load in the shown page, as in Arc. ⇧-click opens a standard window, and ⌘⌥-click
another Little window. There is no Peek and no split.

**Open in** (⌘O, the button, the green button, or a Space from the chevron's
list with ⇧⌘O) moves the shown page live to the top of the Space, selected, in
the front-most standard window that shows it, else the front-most standard
window, which switches to it. The button names the Space the front-most
standard window of the profile shows, else the profile's first, worked out when
the window opens and each time it becomes key. A Space of another profile asks
first and loads the page again there. The Little window then closes, as in
Arc, and any other page it has goes to the Archive.

The chevron's list is a clear window of its own over the Little window, as
Arc's, drawn over the button. It has the keyboard while it is open: typing
searches the Spaces, ↑ and ↓ move the one lit row, Return moves the page to
it, and Escape, a click elsewhere or losing the keyboard closes it. The row
lit at first is the button's Space; after that it is the last one the pointer
or an arrow reached, and the first match once the search changes.

The profile chip lists the profiles that have a Space, and shows only in a
window made while more than one profile was in use, as Arc's. Switching asks
and makes the shown page again in that profile. As in Arc, the window's other
pages go on running in the profile they were made in, with their own Browser,
and show as they are when they are next shown; a link from one stays in its
profile. A window opened on a link also remembers the profile for the link's
host. Choosing the profile the window has does nothing. Open in tells another
profile by the window's profile, not the page's. So a page left in the old
profile, moved to a Space of the new one, isn't asked about and, as in Arc, is
lost: it shows in the standard window for a moment, closes with the Little
window and is archived from that Space, after the window's other pages. Doing
this Ody's own way is [#169](https://github.com/odybrowser/ody/issues/169).

⌘W closes one page into the Archive and the window goes with its last one; the
red button archives them all. Restore Last Closed Tab has nothing to bring back
here, as in Arc. A Little window whose pages have all been inactive for the time
in Settings ▸ Links ▸ "Archive Little Odys after" (1, 6 or 12 hours) is archived
by a sweep every five minutes, unless a page plays or records. A page that is
shown in a visible window counts as active.

A permission request is a card under the bar with Not Now and Allow, ended only
by its buttons. The first two windows opened by the File menu or a link from
another app carry a tip. The card, the tip, the bar and the list are drawn to
Arc's measures in both appearances.

Developer Tools open in a window of their own, at every open, because the
engine doesn't dock a popup browser's, as ArcCore doesn't. Their menu has no
Dock side. As in Arc, their own ⇧⌘D still docks them into the Little window's
page and changes the profile's dock side, and Open in closes their window as
it moves the page.

## Downloads

A Little window has its own downloads tray, as Arc's: a row of cards along the
bottom of the page, the oldest on the left. From the moment the window is made
it hears of every new download of its profile, whichever window starts it, and
of none that was there before or that an incognito window starts. Each window
keeps its own list. As in Arc, a profile switch doesn't move the tray: it goes
on with the downloads of the profile the window was made in.

A card is 250 × 56 with the file's icon, its name and the Library's line under
it; while the download runs the icon has a ring that fills clockwise. The row
is 20 pt in from the left and bottom, has no cap, and scrolls sideways when
the cards outgrow the window; a new card isn't scrolled into view. Only the
cards take clicks and scrolls: the strip around them leaves them to the page.
Nothing is animated. The tray doesn't show while the window is its bar alone,
and a download that started meanwhile has its card once the window is a page.

A click on a finished card opens the file; on any other card it does nothing.
A second click on the same card does nothing either until another card is
clicked or the row changes, as in Arc. The ✕, which shows with the hover
colour only under the pointer, removes the card and cancels the download
unless it finished or was already cancelled; a finished file stays. A card
never goes by itself.

As in Arc, the tray takes no failed or paused event, so such a card stays as
its last update left it. A download cancelled elsewhere reads "Cancelled · from
‹site›", and one removed from the Library leaves the tray. While the engine
asks where to save, there is no card, and cancelling there leaves none.
Several downloads from one page raise the permission card.

The window's record keeps the tray as Arc's `DownloadsState`: a list of Arc's
`DownloadData`, each a download as the window last heard of it, saved under
Arc's keys. A status is coded as Arc's, the case's name over its fraction or
over `true`. A paused one is written without its fraction and has no arm to
read it back, so its window's style reads as a standard one, as Arc's. The
site's registrable domain is Ody's own field and isn't saved: Arc works the
site out from `sourceURL` where it shows it. The line under the name is the
Library's, made from the saved download.

The tray takes the engine's events as Arc's `LittleBrowser` reducer takes its
download manager's: `create`, `update` and `cancel` only, and never the list
the context already had. The app keeps one subscription to each engine
context's downloads, and the window listens through it to the regular context
of the profile it was made in; the ✕ cancels through the same context. The ✕
takes the card away first and cancels after. The listener ends with the
window.

## Saved state

The application database records the window kind. A Little window uses
a window-scoped Space. [LittleRestoring][restoring] allows a Little
window to return after an automatic update. Closing the window archives
its tabs. A window left open at quit and not restored is archived on
the next launch. See [window recovery](../store-shell/README.md#closed-and-reopened-windows-odys-own).

<details>
<summary>Former JSON records and Arc observations</summary>

A Little window is a window style, as Arc's: its record in `windows.json` has
`style.little` where a standard window has `style.standard`, under Arc's keys.
It holds the session (id, entry point, preferred frame, start time), the
profile, whether to show the profile chip, whether the window is its bar or a
page, and the tray's downloads as Arc's `DownloadData`, the ones still running
as they last progressed. Its pages are in a `littleBrowser` container in `sidebar.json`. Both
files are saved together a few seconds after a change. The frame is not in the
record; the open Open in menu, the tip and the Open in target are rebuilt.

The entry point is coded as Arc codes it, the hot key's case included: Arc
writes it as a link with no address, which doesn't read back, so that record
reads as a standard window's. A paused download is written the same way.

At a quit nothing is closed or archived. A key Little window that is its bar
alone closes first when Quit is chosen; the others are written to the files as
they stand. At the next launch AppKit hands a Little window back and it is
refused: Arc restores one only on the relaunch after an automatic update, which
Ody hasn't. Its record goes at the first save. Its container and pages stay
until some window closes, then go without an Archive row. The idle sweep runs a
second after launch and takes such a container's pages into the Archive first
when they were all inactive for the set time.

</details>

[restoring]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/LittleOdy/LittleRestoring.swift

## Engine

A Little window's Browser is Chromium's popup type. Patches 0025 to 0028 give
the app's split view and Little window dispositions of their own, add the menu
command, keep a popup's new tabs in its own strip and keep a popup from asking
for the last session. Patch 0029 tells a popup's DevTools frontend it can't
dock, which is upstream's rule and ArcCore's. The menu's open comes to the app as an address, which
opens its own window. Blink's ⌘⌥-click reaches the app as a background page.

## Ody's own

- The record's profile is Ody's profile ID, and its dates are in the file's
  date form, as everywhere in Ody's files.
- A card in a light window: its text and the ✕'s hover disc mirror the dark
  one, which is the only one seen in Arc.
- The icon of a download that still runs is drawn large in its circle, as
  seen in Arc, at a size and offset read off a capture.
- The pages the sweep archives from a window that didn't come back are filed
  under Little Arc; Arc's source for them is unknown.
- Close Little Ody Windows closes each one as its close button does; what Arc's
  row does to a window is unknown.
- A window made from the Dock menu brings Ody forward, which the Dock doesn't do
  for a menu row; where Arc does it is unknown.
- AppKit's saved state says only that the window is a Little one; Arc's also
  says minimised and full screen, for every window.
- Escape keeps a page window; what Arc's does wasn't seen.
- A ⌘⌥-click's page is the engine's, moved to the Little window on the opener's
  profile; who makes it in Arc is unknown.
- With no standard window open, Open in opens one on the Space; Arc's code
  makes none.
- Open Link in Little Ody inside a Little window opens another.
- The Library and Downloads menu items are off in a Little window.
- Peek Expand and Archive Restore on an address that Air Traffic Control routes
  to Little Ody go where Most Recent Space would. A page's own link opens a
  Little window, as in Arc.
- The profile chip's glyph: Arc draws the profile's own icon, and Ody's
  profiles have none yet.
- The Open in list is never narrower than 244 pt; Arc's was only seen under a
  long Space name.
- How far the card's shadow spreads while the window covers the screen.
- Arc's window presents through the controller its Peek uses. Ody's Peek is a
  view inside its window, so the Little window has that controller to itself.
- The bar has no grain.

## Not here

Extensions in the bar, a menu-bar launcher, and back with no history closing a
page to its opener, which is Arc's rule in every window.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Little Ody views and native code

From `LittleBrowser/GlobalHotkeyManager.swift`, now `Features/LittleOdy/macOS/GlobalHotkeyManager.swift`.

- **`GlobalHotkeyManager`**: Arc's `GlobalHotkeyManager`: the New Little Arc Window shortcut as a Carbon hot key, which fires while another app is in front. Registered while its switch is on, and again whenever the shortcut changes.

From `LittleBrowser/LittleBrowserDownloadsTray.swift`, now `Features/LittleOdy/macOS/LittleBrowserDownloadsTray.swift`.

- **`LittleBrowserDownloadsTray`**: Arc's `LittleBrowserDownloadsTrayViewController`: one row of cards along the bottom of the content, oldest first, with no cap, nothing animated and no scroll to a new card.
- **`LittleBrowserDownloadsTray.selectedID`**: As seen in Arc: a click opens a finished card's file only when it selects the card, so a second click on the same card does nothing until the row changes or another card is clicked.
- **`LittleBrowserDownloadsRow`**: The row scrolls sideways under a card, and only a card takes a click or a scroll: the strip around the cards leaves them to the page, as Arc's `PassthroughView` does.
- **`LittleBrowserDownloadCard`**: Arc's `LittleBrowserDownloadsTrayItemView`.
- **`LittleBrowserDownloadCard.fill`**: Arc's `DownloadItemBackground` and its hovered one.
- **`LittleBrowserDownloadIcon`**: Arc's `IconWithProgressIndicatorView`: the file's icon cut to a circle, ringed clockwise from the top while the download runs.
- **`LittleBrowserDownloadIcon.lightTrack`**: Arc's `DownloadProgressBarBackground` and `LoadingPageBorder`.
- **`LittleBrowserDownloadIcon.exists`**: As seen in Arc: the icon of a file that isn't there yet, or no longer, is drawn large and off centre.

From `LittleBrowser/LittleBrowserMoveMenuWindowController.swift`, now `Features/LittleOdy/macOS/LittleBrowserMoveMenuWindowController.swift`.

- **`LittleBrowserMoveMenuWindowController`**: Arc's `LittleBrowserMoveMenuWindowController`: the Open in list is a clear window of its own, as big as the Little window and over it, that has the keyboard while it is open and goes when it loses it.
- **`MoveMenuContent`**: The Little window's palette and appearance, which the list is drawn in as the bar is.
- **`LittleBrowserMoveMenu`**: Arc's `LittleBrowserMoveMenuView`, expanded: over the button, a little wider above and to its right. As seen in Arc, one row is lit at a time: the button's Space at first, then the last one the pointer or an arrow key reached, and the first match once the search changes.
- **`LittleBrowserMoveMenu.litID`**, at `.frame(width: max(button.width - 4, 244))`: Ody's own floor: Arc's width was only seen under a long Space name.
- **`LittleBrowserMoveMenu.body`**, at `.task { searching = true }`: Once the window has the keyboard: a field focused as it appears doesn't take it.
- **`LittleBrowserMoveMenu.spaces`**: As seen in Arc: the button's Space, then the others in the sidebar's order, of every profile.
- **`LittleBrowserMoveMenu.Row`**: As seen in Arc: the icon is the Space's colour under a white glyph in a dark list, and a pale wash of it under a glyph in the colour in a light one.

From `LittleBrowser/LittleBrowserWindow.swift`, now `Features/LittleOdy/macOS/LittleBrowserWindow.swift`.

- **`LittleBrowserWindow`**: Arc's `LittleBrowserWindow`, a panel as Arc's is.
- **`LittleBrowserWindow.dismiss`**: Arc's dismiss, run before the window closes: it calls back once the window may go.
- **`LittleBrowserWindow.coversScreen`**: While the window covers its screen for a present or a dismiss, menu bar included as Arc's does.
- **`LittleBrowserWindow.show`**: Arc's show. Over a full-screen window on the session's screen the panel joins that Space and leaves the app as it is; anywhere else it is an ordinary window and the app comes forward on the next turn. Either way it comes to the active Space, which `makeKey` undoes.
- **`LittleBrowserWindow.makeKey`**: As Arc's: over every app's windows as it becomes key, and back to the normal level on the next turn.
- **`LittleBrowserWindow.toggleFullScreen`**: As Arc's: full screen is an ordinary window's, whatever the panel was shown as, and leaving it changes nothing back.
- **`LittleBrowserWindow.cancelOperation`**: A panel's own Escape closes it. Arc's override calls that and then its Escape action; what the two do to a page's window wasn't seen there, so keeping the window is Ody's own.
- **`LittleWindowViewController`**: Arc's `LittleWindowViewController`.

From `LittleBrowser/ModalWindowLayoutController.swift`, now `Features/LittleOdy/macOS/ModalWindowLayoutController.swift`.

- **`ModalWindowLayoutMode`**: Arc's `ModalWindowLayoutMode`.
- **`ModalWindowLayoutMode.screen`**: See-through, without a shadow and as big as its screen, the card at `contentRect` on the screen. As seen in Arc, it takes the clicks that miss the card.
- **`ModalV2HostView`**: Arc's `ModalV2HostView`: the window's card. It takes no click while it moves.
- **`ModalWindowLayoutController`**: Arc's `ModalWindowLayoutController`, with its host's present and dismiss. A link's Little window covers its screen while its card grows out of the point it was opened from and shrinks back into it, so the card is never cut to the frame it ends in.
- **`ModalWindowLayoutController.cornerRadius`**: Arc's `fullbleed` host: these stay through a transition.
- **`ModalWindowLayoutController.sourceWidth`**: Arc's `tweenFromSource`: the card starts as wide as this, at its own proportions.
- **`ModalWindowLayoutController.init`**, at `card.layer?.shadowRadius = 22`: Ody's own: how far the shadow spreads wasn't read in Arc.
- **`ModalWindowLayoutController.screen`**: Arc takes the window's screen, which a window not yet shown hasn't.
- **`ModalWindowLayoutController.present`**: As Arc's present on Peek's expansion spring, from a point on the screen.
- **`ModalWindowLayoutController.dismiss`**: As Arc's dismiss on Peek's collapse spring, back into the point.
- **`ModalWindowLayoutController.transition`**, at `CATransaction.setCompletionBlock { [weak self, card, transitions] in`: A dismiss that takes over a present is the one that finishes.
- **`ModalWindowLayoutController.transition`**, at `if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {`: As Arc's with Reduce Motion: the card fades where it is.
- **`ModalWindowLayoutController.transition`**, at `if !expanding {`: As seen in Arc: a closing card is gone well before it reaches the point.
- **`ModalWindowLayoutController.held`**: AppKit owns the layer's own values, so a dismiss holds its last frame until the window is ordered out.
- **`ModalWindowLayoutController.spring`**: ARCUI's `CASpringAnimation(dampingRatio:frequencyResponse:)` on Peek's expansion and collapse springs.
- **`ModalWindowLayoutController.endTransition`**: After a present: the held animations go, with the card where they left it.

### Little Ody rules

From `LittleBrowser/LittleBrowser.swift`, which is gone. Its members are in `Features/LittleOdy/LittlePreferences.swift`, `Features/LittleOdy/LittleEntryPoint.swift`, `Features/LittleOdy/macOS/LittleBrowserFrame.swift`, `Features/LittleOdy/macOS/LittleWindowState.swift`. The reader of older data keeps the saved shape as `LegacyLittleState`.

- **`LittleBrowserState`**: Arc's `LittleBrowser.State`. What Arc's `PersistedLittleBrowserState` codes is saved with the window, under Arc's keys; the rest is rebuilt.
- **`LittleBrowserState.ModalState`**: Arc's `ModalContent.PresentationState`: `initial` while the window is its command bar alone.
- **`LittleBrowserState.profile`**: Ody's profile ID, where Arc writes its own profile value.
- **`LittleBrowserState.shouldShowProfileIndicators`**: As Arc's: whether more than one profile was in use when the window was made.
- **`LittleBrowserState.destinationSpaceID`**: Arc's `moveToListDestinationInfo`: the Space "Open in" names.
- **`LittleBrowserSession`**: Arc's `LittleBrowserSession`, replaced when a link reuses the window.
- **`LittleBrowserSession.init`**: As Arc's `createLittleBrowserSession`: a link's window is anchored on the pointer, the others at the top right of the pointer's screen.
- **`LittleBrowserSession.screen`**: As Arc's: the screen that holds the anchor.
- **`WindowFrame`**: Arc's `WindowFrame`, the anchors Ody has callers for.
- **`LittleBrowserEntryPoint`**: Arc's `LittleBrowserEntryPoint`, the cases Ody has callers for.
- **`LittleBrowserEntryPoint.url`**: As Arc's: what a later link is matched against, which a ⌘⌥-click's window never is.
- **`LittleBrowserEntryPoint.showsTip`**: As seen in Arc: shown for a link from another app and the File menu's item, not the hot key's.
- **`LittleBrowserEntryPoint.encode`**: As Arc's coding: the hot key is written as a link with no address, which doesn't read back, so its window's style reads as a standard one.
- **`LittleBrowserPreferences`**: Arc's defaults for Little Arc, under its keys.
- **`LittleBrowserPreferences.shortcutID`**: Arc's ID for New Little Arc Window, whose shortcut the global hot key follows.
- **`LittleBrowserPreferences.preferredProfile`**: As Arc's `URL.preferredProfile`: the profile a Little window of the host was last switched to.
- **`AutoArchiveLittleArcThreshold`**: Arc's setting 71, the three its picker offers and the one it keeps for testing.
- **`LittleBrowserFrame`**: Where Arc puts a Little window, as its Peek layout controller does.
- **`LittleBrowserFrame.preferredBarSize`**: Arc's session keeps these for its bar, though the bar is laid out at `barSize` inside `screenMargin`.
- **`LittleBrowserFrame.savedRectKey`**: Arc's key, which its Peek windows share: the last page window's frame, written when one is moved or its resize ends.
- **`LittleBrowserFrame.first`**: As Arc's first frame, from the session's anchor: a bar under its top right corner; a link's window down and right of the newest other Little window, at its size, else the saved size about the anchor.
- **`LittleBrowserFrame.page`**: As seen in Arc: a bar grows into the saved size about its own centre.

### Files outside the feature folders

From `LittleBrowser/WindowModel+LittleBrowser.swift`, which is gone. `LittleController` and `StoreLittleHost` keep the rules. The members are named as they stood.

- **`WindowModel.updateLittleDestination`**: As Arc's: worked out as the window is made and each time it becomes key, and not when its profile changes.
- **`WindowModel.moveLittlePage`**: Arc's `moveContentToStandardGlobalWindow`: the shown page goes, live, to the top of the Space in the standard window the app picks for it.
- **`WindowModel.littleProfiles`**: As seen in Arc's chip: the profiles that have a Space.
- **`WindowModel.showLittleTipIfDue`**: As seen in Arc: the tip counts each showing, twice at most, and only its ✕ takes it away.
