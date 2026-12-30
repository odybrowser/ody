# Peek

A Peek shows a page over the window as part of the tab it was opened from.

Say you keep a project board pinned and click a link in it to another site. The
board stays where it is and the link opens in a card over it. Read it and press
Esc to go back to the board, or expand the card to keep the page as a tab.

**On this page**

- [Settings](#settings): the two switches and what each fallback does
- [When a Peek opens](#when-a-peek-opens): link rules, sign-ins, typed addresses
  and scripts
- [How a Peek looks](#how-a-peek-looks): geometry, toolbar, sidebar and motion
- [Working in a Peek](#working-in-a-peek): shortcuts, Escape and links inside
- [Keeping, closing and restoring a Peek](#keeping-closing-and-restoring-a-peek)
- [Peeks from the Archive](#peeks-from-the-archive)
- [Air Traffic Control](#air-traffic-control): routing links to Spaces

## Settings

Settings → Links has two independent switches, both on by default. They apply
across windows and profiles.

- **Shift-click Peek.** With it off, Ody honors Chromium’s request for a new
  browser window. That fallback is Ody’s choice.
- **Automatic Peek for Favorites and Pinned tabs.** With it off, the links it
  would have peeked open a new tab instead, as in Arc: the switch picks a Peek
  or a tab for the page, and the pinned tab keeps its address either way. A
  Shift-click still opens a Peek while its own switch is on.

The pane's other controls are [Little Ody](../little-ody/README.md)'s.

## When a Peek opens

By default, these open a Peek, as in Arc:

- from a pinned tab, cross-host link clicks, `target=_blank` links,
  `window.open` calls and sized popups
- from any tab, a Shift-click on a link, which Chromium reports as a new-window
  open

Same-host links navigate the pinned tab in place, and so do links to the host
of its saved address. The rule compares hosts, not origins: Arc peeks
`example.com` → `www.example.com` and navigates an http → https change in place.

A pinned tab or Favorite that is a pane of a [split view](../split-view/README.md)
navigates freely, as an unpinned tab does: Arc's rule stops at a split view
ancestor.

### How a link is judged

Core does what ArcCore does: every page has Chromium's renderer preference that
hands every top-level navigation to the browser, so the navigation reaches the
page's `OpenURLFromTab`, which asks the app through ODK before a link navigates
the page. The app answers from the page's tab, as Arc's `navigationAction` does,
and a link it turns away becomes a new page, reported like any opened page.

Core asks whatever made the request and whatever the two addresses are, as
ArcCore does. A few addresses are special:

- A pinned tab on a `file:` or internal page follows the same rules.
- An address the browser refused the page, `about:blank#blocked`, goes nowhere.
- A link another app opens, `mailto:` and the like, navigates, and the engine
  hands it to that app; Arc's app does that before its rules too. One no app
  opens goes through the rules.

### Sign-ins stay in the tab

A sign-in stays in the tab, as in Arc. A link to a known sign-in address
navigates in place. Arc's nine rules, `URL.isKnownAuthFlowURL`, cover:

- a `login` path or an account-like host label on the same registrable domain
- `console.` before the tab's host
- any `oauth` host or path
- Google, Apple, Okta, Microsoft and Atlassian addresses

When the page's address changes to such an address on another host, by a link or
by a redirect, the page is unlocked for the sign-in and every link navigates in
place, whatever its host, until the page is back on the host it left or on its
saved host.

The address is the committed one, `Page.committedURL`, as Arc's page URL is: one
that a load asks for and is redirected away from never opens the lock, and is
never the host the page left. The first address a page leaves is its tab's saved
one, where Arc's page state starts, so a page that comes up already on a sign-in
page is unlocked.

The registrable domain comes from the DomainParser package at the version Arc
bundles.

### Addresses typed in the command bar

An address given to the tab in the command bar is judged by the same rules, as
Arc's `navigateWindowContent` does. From a locked pinned tab or Favorite:

- One on another host opens an ordinary tab at the top of the Space and leaves
  the pinned tab where it is.
- One on the tab's host, on its saved host, a known sign-in address, or any
  address while the page is unlocked loads in place.

Until the page's first commit the tab is judged from its saved address, where
Arc's page state starts. A search goes the same way, which is unverified in Arc.
The new tab opens in the Space in front; Arc also asks its routes there.

### Scripts, redirects and forms

Script navigations without a gesture peek too, as Arc's do; a server redirect to
another host follows in place, since the decision is made once at the start.

Form submissions, client redirects such as `location.replace` and blank loads
never leave the renderer: Chromium's own check hands all of them over, and patch
0006 adds the exclusions Arc's renderer has. The port and Arc's exclusions for
meeting-join links are untested.

## How a Peek looks

The Peek is a view in the window, not a window of its own, with Arc's measured
geometry: 80% of the content area's width by the height minus 23 pt, centered 11
pt from the top, with 8 pt corners, no border and the page card's shadow, on
Arc's `Gray1` card, near-white or near-black. Over the card is the page's root
background colour, as under the window's page card, so a page that draws nothing
shows its own colour.

Loading shows as Arc's pill in the margin above the Peek. Under it the opener's
card fades to 30% and shrinks 9 pt at each edge, as Arc's does, and nothing else
is dimmed.

✕ and Expand sit 13 pt right of its top corner as Arc's modal buttons: the glyph
in a capsule of the Space theme's `backgroundExtra`, in its `foregroundPrimary`,
with a shadow that strengthens as the button lifts under the pointer.

### With and without the toolbar

The 31.5 pt toolbar with back, forward, reload or stop and the scheme-less URL
with the host in bold shows only with View ▸ Show Toolbar, as Arc's does. It
takes its page's colour and inks as the
[window's toolbar](../sidebar/README.md#toolbar-colour) does: in Arc it is the
same view, and the Peek's page is sampled as any page a toolbar shows.

With the toolbar hidden the page starts at the Peek's top and the sidebar stands
in for the toolbar: its URL field shows the Peek's host, its back, forward and
reload act on the Peek, and a permission prompt from the Peek hangs from the
field's Site Controls button, bringing a hidden sidebar out as a page's prompt
does.

### The sidebar and window beneath

The docked sidebar stays clear of the Peek and live, and a floating sidebar
comes out over it, whole and live across the overlap, as Arc's does: a click on
it doesn't close the Peek.

The opener's row carries the Peek page's favicon as Arc's badge, a 24 pt tile of
black at 7% (white at 8% in dark) with 6 pt corners. The window title reads the
Space name while a Peek shows, and keyboard focus goes to the Peek page.

### Opening and closing motion

The card grows out of what opened it and goes back there, as Arc's does
(`performExpandedAnimation`, read in 1.177.0).

**The source.** Its source is the element under the pointer in the opener's page
with a picture of it, which the engine gives as Arc's ADK does: the element's
frame, and none while a text field has focus. Without one it is Arc's 80 × 40 pt
on the pointer, and for a close with nothing to go back to, the middle of the
opener's page. Which source Arc picks for which Peek wasn't traced; the element
is what its recordings show for a link.

**Opening.** The card starts as its own top, cut to the source's shape and
scaled onto it, opaque from the first frame with the source's picture over it.
It springs to its place (response 0.245, damping 0.865) while the picture fades,
the corners go to 8 pt, the shadow comes in and the buttons slide out from under
its right edge; the page keeps its size throughout.

**Closing.** Closing runs back on Arc's collapse spring (0.225, 0.895), the
picture fading back in over the last of it; with no picture the card fades
instead. The page is asked to close once the card is back at its source, Ody's
own order, so a page that asks to stay brings the card out again with "Leave
site?" over it.

The opener's card dims and comes back on the same two springs. Under Reduce
Motion the card fades in place over 0.3 s. A Peek shown again with its tab is
simply there, and so is one made behind another tab. The two-finger swipe,
Expand and Add to Split View keep their own motion.

## Working in a Peek

Selecting another tab or Space hides the Peek and keeps its page alive;
reselecting the opener shows it again. The page's history is its own.

| Command | While the Peek shows |
| --- | --- |
| Back, Forward, Reload and Stop | Act on the Peek |
| ⌘W | Closes the Peek, Arc's shortcut for it |
| Tabs ▸ Expand Peek ⌘O | Expands the Peek, Arc's shortcut for it |
| Esc | Closes the Peek too, [as below](#escape) |
| ⌘L, New Tab, Pin Tab and tab switching | Keep acting on the window beneath, Ody's own choice |

Arc's ⌘L opens its command bar prefilled with the Peek's URL, which Ody doesn't
have.

### Escape

Esc follows Arc's `onEscapeKeyPressed`. An Escape the page leaves alone closes
the Peek at once, through View's hidden Exit item, Arc's, which the engine
offers the key to.

For an Escape the page reports, a load in front stops first and the Peek stays.
Otherwise the Peek closes, unless the page took the key down or has a text field
active: then the first Escape only arms, with nothing shown as in Arc, and a
second within a second closes; later it arms again.

The command bar, a dialog, a field of the window and a page in full screen keep
their Escape. Arc's ten-second wait while the page uses the camera or the
microphone, and its translation bubble, aren't here.

Exit is a binding like any in Settings ▸ Shortcuts: set to override the page it
closes without asking, and with no key or the page first it always asks.

### Links inside a Peek

- **Plain links** navigate the Peek.
- **`target=_blank` and `window.open`** make a selected tab after the opener's
  earlier children, which hides the Peek until the opener is reselected.
- **A ⌘-click** makes a background tab there and leaves the Peek up.
- **A Shift-click** makes a tab too, Ody's own choice.

## Keeping, closing and restoring a Peek

### Expand into a tab

Expand follows [Air Traffic Control](#air-traffic-control), as Arc does. Within
the opener's Space, the new tab follows the opener's earlier children. In
another Space it goes to the top, and the live page moves with its history.
Expand makes a new tab even when one is already at that URL, as Arc's does.
Tabs ▸ "Open in ‹Space›" names the shown Space wherever the route goes, as Arc's
does.

A link to another site whose route goes to a Space of another profile opens no
Peek, as in Arc: it loads afresh in a new tab there, with automatic Peek on or
off.

### Add to a split view

The third control, Arc's Create Split View or Add to Split View, makes the
Peek's page a pane on the right of the tab it was opened from; Ody's own for
now, it shows only where that tab can take a pane, so not on a pinned tab or a
Favorite. Arc's copy-link icon doesn't exist in Ody yet.

### Close and archive

✕, a click on the backdrop and ⌘W close the page as the user would, so a
`beforeunload` handler can keep the Peek with "Leave site?" over it, as Arc
does. Once the page is gone it is archived under the tab's Space. Archiving the
opener, closing a window that still holds it and quitting archive it too. A page
that closes itself leaves no entry.

When another window takes the tab's page, on selection or because its window is
closing, the Peek goes with it, as Arc's does. See
[which window holds a page](../sidebar/README.md#which-window-holds-a-page).

A tab has one Peek: a new request while one is up closes the current one as ✕
would and archives it at once, Ody's own choice.

Nothing about a Peek is saved, so none survives a relaunch, as in Arc.

### Bring a closed Peek back

⇧⌘T in the window that closed a Peek selects its tab and brings the Peek back
over it with its history, removing the entry, as Arc does. Nothing shows when
the tab already has a Peek, or when the tab is gone, which also keeps the entry.
A Peek that closed itself, one replaced by a new request and one archived with
its opener are not brought back. ⇧⌘T takes Peeks and tabs in the order they
were closed, newest first: a tab, then a Peek, then a split come back as the
split, the Peek and the tab.

Restore in the Archive makes the entry a tab at the top of the unpinned section,
not selected, as Arc does. A route to another Space than the shown one decides
the Space. Otherwise it goes back to the Space it came from, and to the shown
Space when that one is gone; the Default doesn't apply. A toast says "Tab
restored to ‹Space›. Click to view.", and a click on it leaves the Archive and
selects the tab.

## Peeks from the Archive

Clicking a row in the [Archive](../sidebar/README.md#the-archive) shows the
entry's page in a Peek over the list, made from the saved URL with no history,
centered over the whole window as Arc does over its Library, with nothing dimmed
behind it; the entry stays.

- **Expand** removes the entry and puts the tab, selected, at the top of the
  unpinned section of the Space the window shows, ignoring routes, as Arc does.
  An entry of another profile than the shown Space's cannot go there, as its
  page belongs to its own profile. It goes to the Space the Library's Restore
  would choose in that profile, the window switches to it, and the Peek's
  toolbar names that Space. Ody's own: Arc's Expand across profiles was not
  seen. The tab is committed before the preview is dismissed, so a refused
  commit leaves the Peek and the entry as they were.
  When another window has already brought the entry back, Expand selects that tab
  instead of adding a second row, Ody's own choice after Arc's ⇧⌘T, which
  selects a tab that is already open.
- **Closing** it, or leaving the Archive view, closes the page and keeps the
  entry; leaving the view is Ody's own choice.
- **A page such a Peek opens** has no tab to join, so it goes to the top of the
  shown Space, Ody's own choice.

## Air Traffic Control

Air Traffic Control sends links to a Space by their address. For example, a
route for your issue tracker can open links you click in Mail in your work
Space. Links inside Ody follow routes too, with the exceptions below.

### Set up routes

In Settings → Links, choose **Air Traffic Control…**. As in Arc, **New Route**
adds a row at the bottom: **Contains** or **Is equal to**, a URL pattern, and
the Space it opens in. The **Default** menu handles links from other apps that
no route matches.

Both menus list every Space as "Space (Profile)", then **Most Recent Space**
and **Little Ody**, which takes links from other apps. Edits apply when the
dialog closes with ✕ or Escape, and blank routes are dropped then. Routes are
kept in `StorableLinkRouting.json`, in Arc's format.

### How a route matches

As in Arc, the first matching route in the list wins.

- **Contains** looks for the pattern anywhere in the URL, ignoring case.
- **Is equal to** compares the host and path, ignoring case, scheme, port,
  query, fragment and a trailing slash; a pattern without a scheme is a host, so
  `host:port` never matches.

A route whose Space was deleted stays, with a blank menu, and its links from
other apps go to Most Recent Space.

### Links from other apps

Links from other apps open in a new tab at the top of the routed Space, in the
last active window, which switches to that Space; Most Recent Space is the
Space it shows. Arc makes a new tab each time, even when one is already at that
URL, and so does Ody.

A page continued from an iPhone or iPad with Handoff, the **Ody from iPhone**
icon in the Dock, opens as a link from another app does, by the same routes
and the same Little Ody switch.

### Links from pinned tabs, Peeks and the Archive

Inside the app only a matching route moves a page, as in Arc, whose lookup there
never reads the Default: a link from a pinned tab or Favorite, Peek Expand and
Archive Restore stay where they are with no route, and with a route to Most
Recent Space, to a deleted Space or to the Space they are already in.

Arc asks from the Space in front, and a page out of sight opens no tab there.
In Ody it opens one only with a click of its own, as the
[sidebar note](../sidebar/README.md#pages-opened-by-other-pages) says.
Ody's own choice is to ask from the Space of the page that opened the link, so a
pinned tab or Favorite still loading behind another profile's Space keeps its
link: the Peek waits on its tab, and a tab it opens joins its own Space.

### Links from ordinary tabs

An ordinary tab's links follow routes too, as in Arc. A link routed to another
Space opens a new tab at the top of that Space, whether it was a plain click, a
new-tab link or a ⌘-click, and the tab it came from keeps its page. A Space of
another profile loads the address afresh in that profile, with no Referer.

The window switches to the routed Space, except for a ⌘-click: its tab stays in
the background, Ody's own choice where Arc's wasn't seen. An address typed into
the tab is routed the same way.

As seen in Arc, a popup routed to a Space of the tab's profile opens there as a
tab too, with its opener kept and no Peek; routed to another profile's Space it
stays where it is, Ody's own. ⇧-clicks and an ordinary tab's ⌥-click splits
aren't routed.

### Links to and inside Little Ody

A link routed to Little Ody opens a Little window, from a pinned tab or Favorite
too once its own rules turn the link away: as in Arc the engine makes its page
in the tab's profile with the link's Referer, and the tab keeps its own. A typed
address routed there opens a Little window on the address.

Inside a Little window no route takes a link out of the window, as seen in Arc:

- A plain click on a link routed to a Space opens it as a new page in front in
  the same Little window, with Back returning to the page it came from.
- A plain click on a link routed to Little Ody opens another Little window,
  whose page the engine makes with the link's Referer, and the first keeps its
  page.
- New-tab links and ⌘-clicks there behave as with no route.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Link routing rules

From `LinkRouting/LinkExplainedOutcome.swift`, now `Features/LinkRouting/LinkExplainedOutcome.swift`.

- **`LinkExplainedOutcome`**: Arc's `LinkRouting.LinkExplainedOutcome`: what a click on a link does with the held modifiers, in words.
- **`LinkExplainedOutcome.makeOnClick`**: As Arc's tables: each row asks that its modifiers are held, not that no others are, top to bottom.

From `LinkRouting/LinkRouting.swift`, now `Features/LinkRouting/LinkRouting.swift`.

- **`LinkSourceComponent.parsed`**: As seen in Arc: host and path, ignoring case, scheme, port, query, fragment and a trailing slash. A pattern without a scheme is read as https, so "host:port" parses as a scheme and never matches.
- **`LinkDestination.ProfileDestination.profile`**: Ody's profile ID where Arc stores its `Profile`. Arc's menu offers no profile, so neither does Ody's.
- **`LinkDestination.target`**: A link from another app or from a page routed to `littleArc` opens a Little window; Peek Expand and Archive Restore, Ody's own, go where the inner destination would.
- **`StorableLinkRoutingState`**: As Arc's `StorableLinkRouting.json`, in its nesting.
- **`StorableLinkRoutingState.rule`**: As seen in Arc: the first matching route in list order.

From `LinkRouting/LinkRoutingClient.swift`, now `Features/LinkRouting/LinkRoutingClient.swift`.

- **`LinkRoutingClient`**: Arc's `LinkRoutingClient`: one for the app, kept in its own file as Arc's.

From `BaseModels/URL+KnownAuthFlow.swift`, split into `Features/LinkRouting/KnownAuthFlow.swift`, `Features/LinkRouting/macOS/RegistrableDomain.swift`.

- **`RegistrableDomain`**: As Arc, which bundles this package at 1.0.0 and reads its list in full.
- **`KnownAuthFlow.isKnown`**: Arc's `URL.isKnownAuthFlowURL(from:)`: its nine rules, any of which is enough.

From `WebContentLifecycleOptimization/URLLockState.swift`, now `Features/LinkRouting/URLLockState.swift`.

- **`URLLockState`**: Arc's `URLLockState` of a web content: while a sign-in has it unlocked, a pinned tab's links all navigate in place.
- **`URLLockState.updated`**: As Arc's `onWebContentURLUpdated` works it out, from the address the page leaves. `savedURL` is a pinned tab's or a Favorite's.

`PageLocks` keeps one state for each page, in `Features/LinkRouting/PageLocks.swift` since Phase 13. It is keyed by `PageID` and is given the registrable-domain lookup, so it names no engine type.

### Peek views and native code

From `PeekDismissSwipe.swift`, now `Features/Peek/macOS/PeekDismissSwipe.swift`.

- **`PeekDismissSwipe.dy`**, at `if dx == 0, dy == 0, phase.contains(.began) {`: A trackpad can begin with zero deltas. Give the page its original begin if it owns the first movement.
- **`PeekDismissSwipe.movingRight`**: Arc's modal uses 75 pt with rightward velocity, 152 pt without, and displays 6% of the translation.

From `ModalContent/PeekTransition.swift`, now `Features/Peek/macOS/PeekTransition.swift`.

- **`PeekSource`**: Arc's `ModalV2TransitionConfiguration`: what a Peek's card grows out of and goes back to.
- **`PeekSource.rect`**: In `view`'s points from its top left.
- **`PeekSource.init`**: Arc's source when it has no element: 80 × 40 on a point.
- **`PeekSource.frameInWindow`**: From the window's top left; nil once the view has left its window.
- **`PeekTransition`**: A Peek's card between its source and its place, as Arc's `ModalV2HostViewController` presents and dismisses one. A card that isn't collapsed is open, so a Peek shown again with its tab never grows a second time.
- **`PeekTransition.expansion`**: Arc's expansion and collapse springs.
- **`PeekTransition.snapshotOut`**: Arc's fades of the source's picture: half the expansion's response, and 65% of the collapse's after 35%.
- **`PeekTransition.crossFade`**: Arc's crossfade under Reduce Motion.
- **`PeekTransition.collapsed`**: A new card stays out of sight here until its source is known, as Arc's host view is hidden until then.
- **`PeekTransition.placed`**: The card's view is up at its source, which SwiftUI needs drawn once before it can spring from there.
- **`PeekTransition.dismiss`**: The page closes once the card is back at its source, so the card has it to show on the way.
- **`PeekTransition.restore`**: A page that asked before closing, or stayed, has its card back.
- **`PeekTransition.keep`**: Peeks that are gone leave nothing behind.
- **`NSView.windowFrame`**: A rect of the view, from its top left, in its window's points from the window's top left.
- **`NSView.pointerLocation`**: Where the pointer is over the view, from its top left; nil outside it.
- **`WindowModel.peekSource`**: As Arc's transition configuration provider: the element under the pointer in the page that opened the Peek, with its picture, or Arc's 80 × 40 on the pointer. Which of its sources Arc picks for which Peek wasn't traced; the element is the one its recordings show for a link.
- **`WindowModel.peekDismissalSource`**: Arc's source for a dismissal without one: the middle of the opener's content.
- **`NSImage.cropped`**: The part of a picture of a view that shows `rect`, in the view's points from its top left.

Related: [UI architecture](../../architecture/ui/README.mdx) · [Sidebar state](../sidebar/README.md) · [Little Ody](../little-ody/README.md) · [Split View](../split-view/README.md) · [Favorites](../favorites/README.md) · [Saved state and recovery](../saved-state/README.md).

Return to the [feature inventory](../README.md).
