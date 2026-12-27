# Recent-tab switcher

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

⌃⇥ and ⌃⇧⇥ switch between a window's recent tabs, as Arc's switcher does. A
quick tap goes straight to the previous tab; holding Control shows a row of up
to five cards to pick from.

## The list

The list is the window's own, built when the shortcut is pressed from the dates
the window already keeps (`lastActiveDates`, else `createdDates`, as Arc's
`itemLastActiveDates` and `itemCreatedDates`): the tabs this window showed or
made, newest first, with the tab it shows moved to the front. It holds tabs of
the window's profile only, from every Space of that profile, Favorites and
pinned tabs among them. A tab enters as soon as it is selected, with no dwell
time, and leaves when it is closed or archived. Five cards are shown; a sixth
is kept out of sight so the row refills when a card's tab is closed. A window
that has shown nothing in the profile has no switcher.

## Keys

The two shortcuts are hidden items of the Tabs menu, as in Arc's, and a page
never gets them. They are the bindings `cycleNextTab` and `cyclePreviousTab`
([Shortcuts](../key-bindings/README.md)), so Settings ▸ Shortcuts can change
them, and the switcher reads the two as they are when it comes up. They close
the command bar first. ⌃⇥ starts on the second card, which is the previous tab, or
on the first when the window shows no tab; ⌃⇧⇥ starts on the last card.

If the shortcuts' modifiers are already up when the shortcut is handled, the
tab is selected at once and nothing is drawn. Otherwise a local event monitor
takes every key until the switcher goes, and the panel appears 0.1 s after the
shortcut. With the default keys:

| Key | Does |
| --- | --- |
| ⌃⇥ (the forward shortcut), → | next card, wrapping |
| ⌃⇧⇥ (the backward shortcut), ←, ⌃\` | previous card, wrapping |
| W | closes the highlighted card's tab as ⌘W would |
| Escape | closes the switcher, the tab stays |
| anything else | nothing, Return and ↑ ↓ included |

Releasing Control selects the highlighted tab the way a click on it would, and
switches Space when the tab is in another. Releasing only Shift keeps the
switcher: as in Arc, the modifiers of any of the shortcuts keep it and any
other change of modifiers commits. A switcher shortcut rebound to a function
key alone has none, so the switcher then stays when every modifier is up,
until Escape or a click, as Arc's monitor reads. Moving the pointer over a
card highlights it and a click selects it.
The app losing focus, or the window changing Space, closes the switcher with
nothing selected. So does the window giving up the keyboard to another window,
which is Ody's own: what Arc does then is unknown.

As in Arc, the cards follow the pointer's moves, so a card that comes up under
a pointer at rest isn't highlighted, and after a close the highlight keeps its
place in the row, which is the card that took the closed one's place. Ody's own:
a tab closed from its card stays out of the row until the switcher goes, a
pinned tab or a Favorite too.

## The panel

A borderless child window of the browser window, centred on its frame, that
never takes the keyboard. The sizes and colours are Arc's as measured: a 190 pt
strip, 32 + 181.75 pt a card wide, with 24 pt corners; each card a 157.5 × 105
picture of the page, its favicon and a one-line title; the highlight a rounded
rectangle in the Space palette's `hover` in dark and its `focus` at half
strength in light, as Arc's. Nothing animates.

## The pictures

A card's picture is the engine's thumbnail of its tab's page, as in Arc:
Chromium's own tab thumbnail, the page's whole view scaled down to about 512
pixels across. The app starts observing a page's thumbnails the first time a
window shows it, and keeps every one the engine makes in its
`ContentSnapshotClient`, named after Arc's cache. Like Arc's it holds 20 pages
in memory and drops the one stored or shown longest ago. The card draws the
picture across its width from the top.

The engine makes a thumbnail at these moments, and a card shows the newest:

| When | As in Arc? |
| --- | --- |
| just after a document's `load` event, shown or hidden | yes |
| just after a URL change inside the document (`pushState`, `replaceState`, a fragment), shown or hidden | yes |
| ⌃⇥ or ⌃⇧⇥ pressed, for the shown tab | yes |
| as the tab stops being the window's shown one | Arc asks for it then too, but gets it only when the tab is next shown |

So a card shows its tab as it was left. Arc's shows it as it was when it last
came back, loaded or changed its URL, since its copy of a leaving tab arrives
late; Ody keeps the picture the same request gives it at once. Nothing else
makes one: not time on screen, a repaint, a title change or a subframe's load.

A tab with a Peek on it has the Peek on its card, as in Arc: the tab's picture
under black at a half, the Peek's page inset 12 pt from each edge with 4 pt
corners and a small shadow, and the Peek page's favicon at the right end of the
title row. A Peek's page is observed from the moment it opens, so its picture
is there for a tab that was left with a Peek on it, and ⌃⇥ asks the shown
Peek's page for a fresh one beside its tab's.

A tab that was never shown has a blank card, as in Arc, and so does a tab
with no page or one whose picture was dropped. While a document loads, its tab
has no thumbnail. After a relaunch the cache starts empty.

Two Chromium patches carry ArcCore's changes to the thumbnail code: when a
thumbnail is ready (0015), and the whole view copied without the strips a
scrollbar would take (0016).

## What is left out

- Arc's flag-gated Cycle Tab Forward and Backward, which walk a per-Space
  history with no panel. The flag is off in Arc as it ships.

| Layer | Holds |
| --- | --- |
| UI | `Features/Switcher/`: the cards' state and `SwitcherController`, with the window controller, the key monitor and the panel view in `macOS/`; the list, commit and close reach the window through `StoreSwitcherHost`; `ContentSnapshotClient/`: a page's last thumbnail |
| ODK | A page's `startObservingThumbnails()`, `stopObservingThumbnails()` and `requestThumbnail()` |
| Core | Observing a page's thumbnails, which subscribes to Chrome's tab thumbnail; the request, through Chrome's own copy |
| Chromium | Patches 0015 and 0016: ArcCore's readiness rule and whole-view copy |

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Switcher views and native code

From `ModalItemSwitcher/ModalItemSwitcherView.swift`, now `Features/Switcher/macOS/SwitcherView.swift`.

- **`ModalItemSwitcherView`**: Arc's switcher panel as measured live (arc-tab-switcher-live.md §4): a 190 pt strip of 181.75 pt cards inside 16 pt, neutral whatever the Space, with nothing animated.
- **`ModalItemSwitcherView.shadowInsets`**: The room the window leaves around the panel for its shadow, as Arc's window has it.
- **`ModalItemSwitcherItemView`**: Reads the model itself, so a card follows its page's title, icon and picture.
- **`ModalItemSwitcherItemView.panes`**: As seen in Arc: a split's card has its panes' pictures in a white frame, as the split lays them out, and a favicon under each in place of a title.
- **`ModalItemSwitcherItemView.vertical`**, at `.overlay {`: As Arc's card for a tab with a Peek: the Peek's page over the dimmed tab's.
- **`ModalItemSwitcherItemView.picture`**: As Arc's card: a picture fills the width from its top, over the grey a page without one has.
- **`ModalItemSwitcherItemView.selectionFill`**: As Arc's focused card: the Space palette's `hover` in dark, and its `focus` at half in light.

From `ModalItemSwitcher/ModalItemSwitcherWindowController.swift`, now `Features/Switcher/macOS/SwitcherWindowController.swift`.

- **`ModalItemSwitcherWindowController`**: Arc's `ModalItemSwitcherWindowController`. While the switcher is up a local monitor takes every key, so the panel never needs the keyboard: a borderless child window centred on the browser window, shown 0.1 s after the shortcut so that a quick tap switches with nothing on screen.
- **`ModalItemSwitcherWindowController.alternatePreviousShortcut`**: Arc's second key for backward, which is no binding.
- **`ModalItemSwitcherWindowController.nextShortcut`**: As Arc's state holds them: the two bindings as they were when the switcher came up.
- **`ModalItemSwitcherWindowController.beginObservingEvents`**: As Arc's, which tests the modifiers of its shortcuts together: with all of them up already, the tap commits at once, and with the default keys Shift alone still down keeps the switcher until it goes.
- **`ModalItemSwitcherWindowController.endings`**: Arc's ends on the app resigning active. Ody's own, where Arc's is unknown: also on its window giving up the keyboard, so that the monitor doesn't take another window's keys.
- **`ModalItemSwitcherWindowController.handle`**: As Arc's monitor: the modifiers of any of its shortcuts keep the switcher, any other change of modifiers commits, and a key it has no use for is swallowed. A shortcut with no modifiers, a function key's, so keeps the switcher with every modifier up, as Arc's monitor reads.
- **`ModalItemSwitcherWindowController.hover`**: As Arc's cards, which follow the pointer's moves and not its presence (ARCUI's `onMouseMove`): a card that comes up under a pointer at rest doesn't take the focus.
- **`ModalItemSwitcherWindowController.layOut`**: As Arc's `windowDidResize:`, which its own change of size reaches: the panel is centred on the browser window's frame and kept on its screen.

### Files outside the feature folders

From `ModalItemSwitcher/ModalItemSwitcher.swift`, which is gone.

- **`ModalItemSwitcher`**: Arc's `ModalItemSwitcher` state, the ⌃⇥ switcher's: a window's recent tabs as cards, one of them focused.
- **`ModalItemSwitcher.Target`**: Arc's `CycleRecentTabsTarget`, the cases its menu items send.
- **`ModalItemSwitcher.itemIDs`**: One more than is shown, as Arc builds it, so the next tab is at hand when a card closes.
- **`ModalItemSwitcher.keptSnapshots`**: The pictures of the cards whose pages this switcher's close dropped; a picture goes with its page otherwise.
- **`ModalItemSwitcher.?`**: As Arc: forward starts on the tab before the current one, which is the second card, or on the first when the window shows no tab; backward starts on the last card.
- **`ModalItemSwitcher.focusAdjacentItem`**: Wraps at either end, as Arc's `itemIdOffset(by:fromID:)`.
- **`ModalItemSwitcher.update`**: The list built again after a close, never empty. As Arc's `updateModalItemSwitcher`, the focus keeps its place in the row and not its tab, so it lands on the card that took a closed one's place.
