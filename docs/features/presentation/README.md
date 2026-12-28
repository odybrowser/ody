# Window presentation and page hosts

The page area of every regular window is
drawn from a `WindowPresentation`, pages are attached through the host ledger
and focus goes through the arbiter. The records behind them are the
[tab model](../tab-model/README.md)'s, read through
[`StorePresentationSource`](#the-source). Until brief 40 a boundary adapter
read the legacy records in its place.

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/Ody/Features/Presentation` | `OdyApplication` | `WindowPresentation`, its snapshot and pane values, the layout preview, `PageHostLedger`, `PageReadiness`, the focus intents and `FocusArbiter`, `StorePresentationSource`, and `SplitEditing`, which [edits a split](#editing-a-split). |
| `ui/Sources/Ody/Features/Presentation/macOS` | `Ody` | `PageHostContainer` and `PageHostView`, placeholders, the page and crashed-page views, the split panes and their handles, `FullscreenPage` and `FocusRouter`. |
| `ui/Sources/Ody/Features/Windows/macOS` | `Ody` | `WindowPageArea`, which composes the panes with their chrome for one window. |

## What a window shows

`WindowPresentation` belongs to one window. It keeps which tab is shown, which
content each tab last had focused, an uncommitted layout and a stable pane ID
per content. Everything else is read on demand from a `PresentationSource`:
the tab's contents in order, its committed layout and each content's
availability.

`snapshot` is a `TabPresentation`: the tab, its context, the panes in order,
the focused pane, the orientation, whether a preview is in effect and the
generation. A `PresentedPane` has its `PaneID`, the embedded `ContentID`, a
share of the extent and a `PaneAvailability`:

| Availability | Means |
| --- | --- |
| `live(page)`, `loading(page)` | This window holds the page and hosts it. |
| `crashed(page)` | This window holds the page; the crashed view takes its place. |
| `creating` | The page is being made for this window. |
| `held(by:)` | Another window holds the page. The pane shows a placeholder. |
| `unloaded`, `failed` | No page. |

| Rule | How |
| --- | --- |
| Stable panes | `PaneRegistry` gives a content one `PaneID` for as long as it lives in the window, across joins, separations and reorders. A view is keyed by it, so a pane that stays keeps its host. |
| Independent focus | `PaneFocus` is per window. Two windows showing one shared pinned split each focus their own pane. |
| Focus repair | When the focused content leaves the tab, focus goes to the next content in the tab's last known order, else the previous, else the last pane. |
| Following a content | When the shown tab is gone, `settle` shows the tab that now holds the content the window last focused. A pane separated from a split is followed this way. |
| Generation | `publish` raises the generation only when the tab, the panes, an availability or the focus changed, and hands a `PresentationChange` with the panes that `left` and `joined` to `changed`. A change of shares alone is not a structural change. |

## Proportions

A committed layout is the tab's own and is shared by every window that shows
it. A resize in progress is the window's.

1. A drag on a handle calls `resize(from:at:by:)`, which keeps the two panes
   beside the handle at 220 pt or more and holds the result as a
   `LayoutPreview`. Only this window's snapshot reads it.
2. `commitPreview()` writes the proportions through the source: a `setLayout`
   edit on the store, or the legacy split record. Every window's snapshot then
   reports them.
3. `cancelPreview()`, a change of the shown tab, or a join or separation that
   changes the tab's contents drops the preview.

`equalize` and `expandFocused` preview and commit in one step. `proposal` and
`pending` add a slot for a drop being aimed and for a pane whose page is on
its way; `slots` is what the split draws.

## One host per page

A page's view can be in one place. `PageHostLedger` decides where.

- A `PageHostContainer` asks with a `PageHostRequest`: the page, the window,
  the pane and the presentation's generation. It gets a `HostClaim` with a
  ticket.
- The newest claim holds the page. Within one window a claim made for an
  earlier generation does not displace a later one, so a view that SwiftUI
  updates late cannot take the page back.
- A covering claim outranks every pane claim of its window, whatever their
  generations. Page fullscreen makes one, so the pane underneath cannot take
  the page back while it lasts and is the claim restored when it ends.
- The container attaches the page's view only while its claim is the holder,
  it is in a window and `WindowPresentation.hosts` still names its pane for
  that page. Otherwise it releases.
- `relinquish` returns `released`, `restored` or `stale`. On `restored` the
  ledger calls the claim underneath, which attaches again: a Peek collapsing
  or a pane closing gives the page back without a round trip through the
  model. A stale release changes nothing, so a view torn down after its
  replacement attached cannot detach the page.
- The engine's close of a page removes its claims.

`PageReadiness` covers a page that the engine has not reported ready to
display, for at most three seconds. `PageReadinessFollower` feeds it from the
page, once per page, and the cover is drawn over the host, so the page keeps
its size while covered. A pane with no page of its own shows the last
snapshot image when one exists.

## Focus

A selection, an attached host, a dismissed overlay, a Peek, fullscreen and a
window becoming key no longer call a page's `activate()`. Each states why it
wants the keyboard on a page, and `FocusArbiter` decides.

| Reason | Yields to | Notes |
| --- | --- | --- |
| `selection` | command bar, dialog, extension request, sidebar preview | Waits one turn of the main queue, so a burst of selections settles once. A newer request replaces a waiting one. |
| `hostAttached`, `overlayDismissed`, `peekReturn`, `windowBecameKey`, `previewClosed`, `fullscreenReturn` | command bar, dialog, extension request | `hostAttached` carries the attached page and is refused when that is not the window's front page. |
| `commandBarDismissed` | dialog | |
| `peekPresented`, `fullscreenEntered`, `navigation` | nothing | Applied to the page they name. |

The surface it reads is the window's: whether it is closing, which blockers
are up, the front page and the presentation's generation. Each decision is
kept in a journal of 64. `FocusRouter` applies a decision by activating the
page. It also keeps the window's first responder while a sidebar preview is
up and puts it back when the preview goes.

A page is activated only once its view is in a window. A decision that would
apply to a page with no host yet is recorded as `awaitsHost` and activates
nothing. The host finishes it: a `PageHostContainer` states `hostAttached`
when it attaches its page's view in a window, and again when it returns to a
window still holding it. The single pane, each pane of a split and the Peek
all pass that on, and it is decided against the blockers up at that moment.

The reason is Chromium's. `RenderWidgetHostViewMac::Focus` takes a view
outside a window for a headless one and marks the widget first responder on a
posted task. The page then reports focus without holding the keyboard, and
the next real request is dropped as redundant. Before this rule a new tab was
asked for focus a turn before its host attached, and on the live engine the
keyboard often stayed on the window, after the tab opened and again after the
command bar closed over it.

## Editing a split

`SplitEditing` is a window's owner of the edits that make, change and end a
split: which tabs may join, the join itself, the pane commands, separating,
flipping, naming and duplicating. It builds into `OdyApplication` since
Phase 13B and holds `any TabPages`, the
[page operations](../window-runtime/README.md#tab-owners) the tab owners
use. `SplitEditing+Tabs.swift` has the edits of a split that exists.

| Asked of it | What it decides |
| --- | --- |
| `canAddPane`, `canOpen` | A tab joins in the shown Space only. A split holds four panes, a Favorite split takes no more and a Live Folder's row joins nothing. Adding an empty pane is also off in a Little window and while another pane waits to be filled |
| `open`, `join`, `commit` | The edits, with each pinned tab or Favorite among `taking` given back to its place as a copy first |
| `addPane` | The empty pane the command bar fills, at an index and orientation |
| `switchToPane`, `switchToAdjacentPane`, `selectSplit` | Which pane takes the focus |
| `separate`, `separateAll`, `movePane`, `flip` | A pane's new tab keeps its content ID where that ID is free as a tab's |
| `rename`, `setIcon`, `resetNameAndIcon`, `duplicate` | The split's own name and icon, and a copy placed after it with new content IDs |

**The copy of a pinned tab or a Favorite.** A pinned tab or a Favorite that
joins a split moves to the Space's list, and a copy with its saved address
and title takes its place. The copy then gets a page. When the original's
page is at another address, the copy loads that address once its page
exists: `commit` asks `TabPages.liveAddress(of:)` and holds the answer as a
[waiting navigation](../navigation/README.md#waiting-navigations). That
lookup reaches the page in whichever window holds it and reads the address
the page is going to, so a tab another window has navigated, or one still
loading, gives its copy the same address as before the move. Without a page
the copy opens at the saved address.

Decided with the move, all Ody's own, as the behaviour is unchanged:

- `SplitEditing` asks for `liveAddress(of:)` and not `address(of:)`. The
  second reads this window's own pages and would miss a pinned tab's page
  held by another window.
- `openNewTabBar` stays a closure that `WindowScope+Wiring.swift` sets, so
  the command bar is not named in shared code.
- `replace(_:with:taking:after:)` moved unchanged. Nothing calls it.

## The source

`StorePresentationSource` reads a tab from the `ContextStores` and
availability from the coordinator's content index, with the tab's real
context and embedded content IDs. `WindowPageArea` gives each pane its
chrome: the top bar, find, toasts and developer mode, each from its feature's
owner.

Briefs 19–39 ran the presentation over the legacy records through
`LegacyPresentationSource`, where a plain tab was a tab of one content with
the same ID and a split record a tab whose contents were its panes. Brief 41
removed it with the pane views that read `WindowModel`.

## Exercising it

A debug-only rehearsal driver exercised this through the steps below until
brief 41 removed it. The steps and what they checked are kept as a record.

| Step | Does |
| --- | --- |
| `presentation` | Reported each window's snapshot, legacy and stored, its slots, the changes and focus decisions since the last report, the front page, the blockers, the window's first responder, how many pages report focus without holding it, every host claim and the claims waiting under one. |
| `previewPanes`, `commitPanes`, `cancelPanes`, `expandPane` | The layout preview, on the legacy presentation or with `stored` on the store's. |
| `showStored`, `settleStored` | Drove a presentation over the stores while the legacy records were still shown. |
| `commandBar`, `focusPane`, `requestFocus`, `closePeek` | Open or close the command bar, select a pane, state a focus reason, close the window's Peek. |

A report's `checks` list what must never hold: a tab shown with no focused
pane, shares that do not add up, a page live in two windows, a page hosted
outside the window that shows it, a shown page whose view is not in the
window, two hosts in one pane, a page holding the keyboard while the command
bar is open, a page that reports focus without holding the keyboard, and a
key window with no blocker whose hosted front page does not hold the
keyboard.

The stub's `fullscreen` control set or cleared a page's fullscreen origin,
which stood in for a page entering and leaving fullscreen and drove the
real `FullscreenPage`. The control went with the driver, so a stub page
never reports fullscreen now.

On the live engine a page can report on itself. A local page that writes its
visibility, size and focus into its title is read back through the sidebar
report, which gives the page's own view of a switch, a resize and a move
between windows.

## Limits

- Peek, Little Ody, the Library and the Archive preview host their pages
  through the ledger but keep their own layout.
- A Peek's claim names no window or pane.
- Find in page, DevTools and the developer toolbar activate their page
  themselves. Docked tools do so only while the page's view is in a window.
- A live page enters fullscreen only from a user gesture, so fullscreen was
  exercised on the stub alone, through its control.
- The sidebar resize and the split handles were not driven by a pointer. The
  rehearsal called the same preview and commit.

## Temporary adapters

None is left. The boundary source, the pane chrome that read `WindowModel`,
its forwards and `SidebarStore.pageHosts` went in brief 41, as the
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-5--presentation-and-sidebar)
records. `ApplicationScope` owns the page hosts.

## Decisions that moved with their members

Kept from the files this work split or rewrote, where they stood as comments.
Members that moved are named where they are now.

### The window's card

From `BrowserWindowView.swift`, which keeps these members. `PlaceholderView` is now in `Features/Presentation/macOS/PagePlaceholders.swift`, `PageHostView` in `PageHostView.swift` and its `Container` is `PageHostContainer`.

- **`BrowserWindowView.body`**, at `let theme = layout.chromeTheme`: As Arc: chrome follows the committed Space while the background follows the pager.
- **`BrowserWindowView.body`**, at `let presentation = layout.sidebarPresentation`: As measured in Arc: hidden, the sidebar is past the window's edge by its width and 10 pt more, and the card is 10 pt in from every edge, a floating sidebar over it. The Library comes in from the left on the pager's progress, the card starts where it ends, keeping its width, and what the progress does to the sidebar is `SidebarHomeTransition`.
- **`BrowserWindowView.body`**, at `let cardSize = CGSize(width: layout.size.width - lead - 10, height: layo…`: As Arc's `DimState`: under a Peek the card shrinks 9 pt at every edge as it fades.
- **`BrowserWindowView.body`**, at `.animation(nil, value: model.selectedTabID)`: A newly selected tab starts at its own Peek scale. As Arc's `DimState` sink: the card dims on the Peek's collapse spring and comes back on its expansion spring.
- **`BrowserWindowView.body`**, at `if let peek = model.peek {`: As Arc: a tab's Peek is over its page and under the floating sidebar, which stays whole and live across it, and leaves the docked sidebar clear; beside the Library it goes where the card goes, Ody's own: Arc's wasn't looked at there. The Archive's Peek is over the whole window.
- **`BrowserWindowView.body`**, at `if progress == 0 {`: Mounted with the sidebar hidden too: a drag that hides the sidebar ends on it.
- **`BrowserWindowView.body`**, at `.overlay {`: As Arc: over the command bar, which ⌘T opens behind a dialog.
- **`BrowserWindowView.fadesCard`**: As measured in Arc: under a Peek over the page, the opener's card shows at 30% over the window's theme, from the moment the Peek's card leaves its source until it starts back.
- **`BrowserWindowView.content`**: As Arc: a split's panes take the page's place.
- **`BrowserWindowView.card`**: Arc's page as measured: a card flush with the sidebar and 10 pt in from the window's other edges, with 6 pt corners, no border and a soft shadow.
- **`BrowserWindowView.card`**, at `let dark = colorScheme == .dark`: As Arc: under a page the card is opaque white or black by the window's appearance, and with none it is `emptyWindowContentBackgroundColor`, white at 0.666 or 0.1 over the Space's theme. A page on its way counts as one: Arc swaps pages in one call, so its card is never see-through under a selected tab.
- **`BrowserWindowView.card`**, at `PageToolbar(model: model, layout: layout)`: A toolbar for each page, so a tab switch shows the page's colour at once, as Arc's toolbar sets its colour without animation when its page changes.
- **`BrowserWindowView.card`**, at `.windowContentGrabber(`: Arc's page starts 32 pt down under its toolbar; Ody's line under the bar is left in the strip, so the strip takes as much of the page as Arc's.
- **`BrowserWindowView.card`**, at `.background(fadesCard ? .clear : fill)`: Faded, the fill would show through the page that covers it.
- **`BrowserWindowView.card`**, at `.overlay {`: As seen in Arc: a tab dragged over the page's middle outlines the page it would be shown in place of.
- **`BrowserWindowView.card`**, at `.background {`: What casts the shadow sits a point inside the card, so it never tints the card's edge, and is cut out under it, as Arc's shadow is as strong under the see-through empty card as under a page.
- **`BrowserWindowView.card`**, at `.overlay(alignment: .top) {`: Ody's own place, in the margin over the card: Arc's with the sidebar showing wasn't measured.
- **`SidebarDocking`**: Whether the sidebar is drawn as the floating panel, over the page: from the start of undocking to the end of docking, as open-arch's `isPanel`. Read off the lock animation's own progress, so the panel stays over the page, which is see-through when empty, until the page has slid out from under it, and a lock no animation ran for still ends docked.
- **`SidebarHomeTransition`**: Arc's docked sidebar while the Library comes over it: it stays where it is, shrinking by a tenth toward a point 26 pt to its right, and fades, gone halfway in.
- **`PlaceholderView.snapshotOpacity`**: Measured in Arc: a placeholder keeps about 57% of its page's contrast.
- **`PageHostView.movedToWindow`**: The host is in a window: only then can the engine give its page the keyboard.
- **`PageHostView.updateNSView`**: A host updated with the view it already placed leaves it alone: another host may have taken it since, as the window's does on Expand, and SwiftUI still updates the Peek's host on its way out.
- **`PageHostView.dismantleNSView`**: SwiftUI draws a split's panes once more on their way out with the tab that replaces them, and drops that pane's host without it ever joining the window, so it hands the view back here.
- **`Container.lender`**: The host the view was taken from, which has it back if this one goes first: SwiftUI brings a pane that is fading out back instead of making a new one, and redraws a card on its way out with the page its panes just took.
- **`Container.fit`**: SwiftUI sizes a new container after its first update, and Chromium drops the saved frame of a page resized while hidden, showing its background until it draws again. So the page keeps its size until the container has one.

### Split panes

From `WindowContents/SplitViewContentPanes.swift`, which is gone. Members are named as they stood there. The layout is `SplitPanesView`, the measures are `PaneMetrics` and `PaneGeometry`, the handle is `PaneHandle`, a pane is `PanePageView` inside `WindowPageArea` with `PaneCardStyle`, the drop slot is `PaneDropSlot`, and `ContentPanelTopBar` with the empty pane's placeholder moved to `Features/Presentation/macOS/ContentPanelTopBar.swift`.

- **`SplitViewContentPanes`**: Arc's split view in the page's place, as measured: the panes share the card's area by their factors, side by side or stacked, 10 pt apart and none under 220 pt, so panes that don't fit run past the window's edge.
- **`SplitViewContentPanes.draggerHandleWidth`**: Arc's `defaultDraggerHandleWidth` and `defaultMinimumPaneWidth`.
- **`SplitViewContentPanes.dropPreviewAnimation`**: As measured on Arc at 120 fps: the panes take a drop's preview over about 0.21 s on a quadratic ease out.
- **`SplitViewContentPanes.dragStart`**: The panes' lengths when a drag began, which it adds its translation to.
- **`SplitViewContentPanes.opensSlot`**: The panes came with a drop's slot, which opens from nothing as Arc's does over a lone page.
- **`SplitViewContentPanes.body`**, at `let resizes = panes.count == tabIDs.count`: Ody's own: equal panes while one is empty or waits for a drop. Arc's sizes beside resized ones weren't seen.
- **`SplitViewContentPanes.body`**, at `let resting = dropTarget == nil ? nil : Self.lengths(stored, in: length)`: As seen in Arc: during a drop's preview a page is moved, not resized.
- **`SplitViewContentPanes.body`**, at `.zIndex(model.selectedTabID.map { pane == .tab($0) } == true ? 1 : 0)`: So the focused pane's glow lies over its neighbours' edges, as Arc's does.
- **`SplitViewContentPanes.body`**, at `if moved != 0, let dragStart {`: A click moves nothing, and leaves a double click's sizes alone.
- **`SplitViewContentPanes.body`**, at `.simultaneousGesture(`: As measured on Arc: a double click gives the two panes beside the handle equal parts, over about 0.19 s easing out.
- **`SplitViewContentPanes.frames`**: The panes' frames in `area`, as the layout places them.
- **`SplitViewContentPanes.resize`**: As measured on Arc: the handle follows the pointer with no snapping, and neither pane beside it goes under the minimum.
- **`SplitViewDraggerHandleView`**: Arc's `SplitViewDraggerHandleView` as measured: the gap between two panes, with a 2 × 24 pt grip in its middle that brightens under the pointer, and the resize cursor over it.
- **`SplitViewDraggerHandleView.body`**, at `let dark = colorScheme == .dark`: As measured over Arc's default theme: white 20 %, and 49 % while the pointer is anywhere on the gap, in dark; black 19 % in light, where its hover wasn't measured.
- **`SplitViewDraggerHandleView.body`**, at `.animation(.easeOut(duration: 0.16), value: hovering)`: Arc's `grabberHoverAnimationDuration`.
- **`SplitViewContentPane`**: A pane as measured on Arc: its bar over its page in a card of its own, and on the focused one a 2 pt outline inside the card's edge with a glow into the gaps beside it.
- **`SplitViewContentPane.restingLength`**: The pane's length while a drop's preview has moved it: its page keeps that size.
- **`SplitViewContentPane.body`**, at `let focused =`: As seen in Arc: no pane is outlined while the empty one waits for the command bar, or while a tab is dragged over the page.
- **`SplitViewContentPane.body`**, at `let shape = RoundedRectangle(cornerRadius: splitID == nil ? 6 : 10, styl…`: LIKELY 10 pt: read off one corner of Arc's pane, 7 pt on a lone page.
- **`SplitViewContentPane.body`**, at `if splitID != nil {`: A lone page under a drop's preview has no bar yet.
- **`SplitViewContentPane.body`**, at `Color.clear.overlay(alignment: .topLeading) {`: An overlay, so a page that keeps its size under a drop's preview doesn't push its pane out.
- **`SplitViewContentPane.body`**, at `PageContentView(model: model, page: page) { model.activatePresented(page…`: A pane's host is made once its page is, after the window activated the page: the focused pane's page takes the keyboard when the host is in the window.
- **`SplitViewContentPane.body`**, at `if isDropTarget {`: Arc's `defaultBorderWidth` and `dropTargetBorderWidth`.
- **`SplitViewContentPane.body`**, at `.background {`: As measured on Arc's default theme: beside the focused pane the gap is lighter by white 16–18 % at the pane's edge, fading out over 10 pt and onto its neighbours' edges, in dark, and darker by black 7 % at the edge in light. Beside an unfocused pane the gap is the window's own, only 8 % darker at the edge.
- **`WindowModel.splitViewFocusColor`**: As measured on Arc's default theme, #2F39FF in dark and #1F2AFF in light: its palette's shaded and darkest entries. LIKELY the same entries on other themes, which weren't measured.
- **`ContentPanelTopBar`**: Arc's `ContentPanel` bar on a split's pane, as measured: 32 pt in its page's colour as the window's toolbar takes it, back and forward at its start, the host in the middle, the whole address in a stacked split, and the ✕ that closes the pane's tab at its end, on every pane, with copy link before the host while there is room and Arc's "Site is not secure" mark on a page that isn't. On the focused pane, reload and Site Controls while it has the room, and the Split View menu before the ✕.
- **`ContentPanelTopBar.reloadMinimumWidth`**: Ody's own cut: Arc's pane had no reload at 278 pt and one at 421 pt.
- **`ContentPanelTopBar.regularToolbar`**, at `SiteControlsButton(`: Ody's own, Arc's narrow pane wasn't seen: without the room the button stays unseen, for the extensions picker to open from.
- **`ContentPanelTopBar.regularToolbar`**, at `if width >= Self.reloadMinimumWidth, page?.url != nil {`: As measured on Arc: copy link goes under about 300 pt, the mark stays.
- **`ContentPanelTopBar.regularToolbar`**, at `if let level = page?.securityLevel, level == .warning || level == .dange…`: LIKELY only on a page that isn't secure: Arc's was seen on plain HTTP pages.
- **`ContentPanelTopBar.regularToolbar`**, at `Button {`: As Arc: the URL opens the command bar on its pane's tab.
- **`ContentPanelTopBar.regularToolbar`**, at `.background {`: Ody's own: a click on the bar focuses its pane, as a click on its page does.
- **`ContentPanelTopBar.regularToolbar`**, at `.overlay(alignment: .bottom) {`: As measured on Arc: a line over the page's first row, lighter on a dark bar.
- **`ContentPanelTopBar.paneActions`**, at `Button {`: As seen in Arc: on a pinned split it archives the pane's tab, and the other stays pinned.
- **`ContentPanelTopBar.splitViewMenu`**: Arc's Split View Options, as seen: its items follow the split's orientation, a pane at an end can't move past it, and a full split takes no pane. Share Split View… is off: Ody has no sharing.
- **`ContentPanelTopBar.splitViewMenu`**, at `Button(`: As seen in Arc: after the pane first, then before it.
- **`SplitViewContentPlaceholderView`**: Arc's `SplitViewContentPlaceholderView` as seen: the empty pane Add Split View opens, in the empty card's fill, with the prompt in its bar, back and forward off, and a ✕ that takes it away.
- **`SplitViewDropTargetView`**: The pane a dragged tab would take, as measured on Arc: no fill, so the window shows through, inside a 2 pt border of white at 0.45 in dark. Light wasn't measured; black at 0.25 there is Ody's own.

### A crashed page

Now `Features/Presentation/macOS/CrashedPageView.swift` and `PageContentView.swift`.

- **`CrashedPageView`**: In place of the engine's view while the page's renderer is gone, as Arc draws its own; the words are Ody's own.
- **`CrashedPageView.body`**, at `.background(.white)`: As Arc: white in either appearance. Its words stay light-appearance grey, Ody's own: Arc's turn white in a dark window and vanish.
- **`View.pageRootBackground`**: As Arc's card: a layer of the page's root background colour under it, none until the page reports one.

### Fullscreen

Now `Features/Presentation/macOS/FullscreenPage.swift`.

- **`FullscreenPage.dismiss`**, at `if page.view.superview === surface, let host, host.hosted === page.view …`: A tab switch or an expanded Peek can give the view a new host while fullscreen is closing.

### Readiness and placeholders

From `WindowContents/WebContentPlaceholder.swift`, which is gone. `WebContentReadiness` is `PageReadiness`, kept per page by `PageReadinessBook`, and `WebContentPlaceholderView` is `ReadinessCover`.

- **`WebContentReadiness`**: Arc's `WebContentViewController` readiness, one per page for its life: a page not ready to display is covered by its placeholder until it is, for at most Arc's `placeholderMaxTimeSec` from its making, on screen or not. So a new page never shows the frame its recycled compositor last drew for another. Arc's remote flag for it is on.
- **`WebContentPlaceholderView`**: Arc's `WebContentPlaceholderView`: its `BackgroundPrimary`, opaque white or black by the window's appearance.

### The layout controller

`Features/Windows/macOS/WindowLayoutController.swift` and its extensions beside it keep these members.

- **`WindowLayoutController`**: Arc's window layout controller, the window's content: it derives how the sidebar is shown from its mode, the pointer and what the sidebar is in the middle of, and lays the sidebar, the Library and the page out by where its pager is. The Library is the pager's first page, 417 pt of travel from the Space beside it.
- **`Hold`**: What keeps a floating sidebar out with the pointer elsewhere, as Arc's does for its menus, drags and popovers. Ody's own: an inline rename does too.
- **`WindowLayoutController.floatingInset`**: As measured in Arc: a floating sidebar is this far in from the window's left, top and bottom.
- **`WindowLayoutController.homeSpring`**: The Library opening and closing from a button, as measured in Arc: critically damped.
- **`WindowLayoutController.spaceCreationCloseSpring`**: The pager settling back once the Create a Space page goes, as measured in Arc.
- **`WindowLayoutController.lockAnimation`**: Lock and unlock, the sidebar and the page changing frames together. Ody's own, by the author's decision: open-arch's 0.18 s ease in and out, not Arc's measured 0.08 s on (0.25, 0.46, 0.45, 0.94).
- **`WindowLayoutController.hoverAnimation`**: The floating panel's slide as measured in Arc: its code reads a period of 0.18 s at the same damping.
- **`WindowLayoutController.resizingWidth`**: The width a drag on the sidebar's edge is at, the layout's own until the drag ends, as in Arc.
- **`WindowLayoutController.isPreviewingGestureHiddenSidebar`**: As Arc's: a docked sidebar dragged below its collapse width shows as hidden, and hides if let go there.
- **`WindowLayoutController.pager`**: Arc's pager over the window's pages, and where it is.
- **`WindowLayoutController.holdsHover`**: Ody's own, by the author's decision: nothing the pager carries takes a hover while it moves or for 0.25 s after, about what Arc's Library leaves before a card's row lights; Arc's Space pages light whatever passes under the pointer. A row lit before the move keeps it until then, as Arc's does while it slides.
- **`WindowLayoutController.leadingSpace`**: The Space whose page is beside the Library's, as Arc's pager starts its Space pages from one: the window's Space on the way into the Library and out of it, so neither passes through the Spaces before it, and the first Space otherwise.
- **`WindowLayoutController.homeOrder`**: The Spaces' order as the Library opened.
- **`WindowLayoutController.spaceCreationPull`**: Arc's new-Space pull: the overshoot past the last Space's page fills the feedback view's ring and arms it, and slides it in, through a spring of 0.4 s at 0.8 that the display link drives, as SwiftUI's don't run while the pager tracks the swipe. Released more than 0.1 s after arming, it opens the Create a Space panel. Ody's own, by the author's decision: it arms at 20 pt of the rubber-banded page and slides in by 13.5, about a tenth less of the fingers' travel than Arc's 22.5 and 15.
- **`WindowLayoutController.pullAllowed`**: As Arc: only a swipe that starts on the last Space, with no panel open, pulls.
- **`WindowLayoutController.runningFade`**: Ody's own, by the author's decision, as open-arch: the Create a Space panel opens and closes in place, the page going and the page coming cross-fading over 0.2 s and the window's theme blending over 0.25 s, where Arc's pager slides the panel's page in and cuts it away. Only a swipe moves it.
- **`WindowLayoutController.laidOutSpaceCreation`**: The panel as last laid out, to fade it out once it has gone.
- **`WindowLayoutController.pendingSpaceSelection`**: As open-arch: a swipe away from the panel selects its Space once the slide is done, so the panel goes with the pages already at rest rather than cutting away mid-slide.
- **`WindowLayoutController.spacesPageScroll`**: Where this window's Library last left its Spaces row scrolled.
- **`WindowLayoutController.iconPickerSpaceID`**: The Space whose name shows the icon picker its menu asked for.
- **`WindowLayoutController.wantsForwardedScrollEvents`**: As Arc's: scroll views send up the horizontal scrolling they have no use for, which the pager takes.
- **`WindowLayoutController.scrollingShouldBegin`**: Arc's gate on a swipe: between Spaces it starts over the sidebar, and with the Library in view anywhere.
- **`WindowLayoutController.sidebarScrollOffset`**: How far the Space pages are scrolled, from the first Space's.
- **`WindowLayoutController.sidebarPages`**: Arc's sidebar pages in order: one per Space, and while the Create a Space panel is open its page, at the slot the Space will take.
- **`WindowLayoutController.sidebarPage`**: Where the sidebar's pages are, in pages from the first.
- **`WindowLayoutController`**, at `guard pager.isAnimating, !pager.isTracking,`: Ody's own: a click cross-fades its two Spaces while a swipe follows the pages under the fingers.
- **`WindowLayoutController.spaceCreationProgress`**: 0 among the Spaces and 1 on the Create a Space page.
- **`WindowLayoutController.dockSpaceCreationProgress`**: The dock's share of the Create a Space slot. Ody's own, by the author's decision, as open-arch's `draftProgress`: it eases to 1 as the panel opens, on its own rather than with the pull's one-frame cut, and follows the pager once a swipe has moved the panel. Driven here rather than by a SwiftUI animation, which would also ease the dock's colours from the theme the panel has already cut away from.
- **`WindowLayoutController.updateDock`**: As open-arch's `SpaceSwitcher`: a spring of 0.3 s at 0.9, quick to start, so the Library button and the plus are fading while the theme is still on its way.
- **`WindowLayoutController.libraryProgress`**: Arc's progress into the Library: 0 among the Spaces, 1 with the Library open, more past it.
- **`WindowLayoutController.spaceTheme`**, at `if model.library == .spaces, homeOrder != nil, let beside = model.spaces…`: The Spaces list opens beside the selected Space. Reordering puts the first Space beside it.
- **`WindowLayoutController.spaceCreationTheme`**: As Arc: the Create a Space panel shows the theme chosen for it, else the default.
- **`WindowLayoutController.spaceCreationFade`**, at `if model.spaceCreation != nil, laidOutSpaceCreation == nil, !spaceCreati…`: A frame can be drawn before the pager has caught up with the panel opening or closing: the fade's first.
- **`WindowLayoutController.addressFieldShift`**: Where the URL field is while the Create a Space panel is in: nil where it always is, otherwise drawn over the pages without taking room, this far across, the Space's page held below it. As open-arch's, it fades with the page under it and slides with it as a swipe brings it back.
- **`WindowLayoutController.chromeTheme`**: The theme the sidebar's and the page's chrome take: the Space's, or the default one on the Create a Space panel. As open-arch, the panel's cross-fade and a swipe away from it switch it halfway.
- **`WindowLayoutController.backgroundThemes`**, at `if libraryProgress > 0, model.library != nil || !pager.isTracking { retu…`: A swipe from the second Space can stretch into the Library while the second Space is still selected.
- **`WindowLayoutController.spaceThemes`**, at `let themes = pages.map(theme(of:))`: The Create a Space page is in its own theme until one is chosen.
- **`WindowLayoutController.spaceThemes`**, at `if !pager.isTracking, restingSpaceID != model.selectedSpaceID,`: As Arc and open-arch: pages moved to a Space further away than the next blend the resting Space's theme straight into the selected one's, never through the themes of the Spaces between.
- **`WindowLayoutController.updatePages`**, at `if let id = iconPickerSpaceID, pager.isTracking || target != .space(id) …`: Ody's own: the icon picker goes with its Space's page, from the moment a swipe starts.
- **`WindowLayoutController.updatePages`**, at `let order = spaces.map(\.id)`: Ody's own, by the author's decision: Spaces reordered in the Library put the first beside it, so a swipe back lands there.
- **`WindowLayoutController.updatePages`**, at `pager.setPages(pages, selecting: target, settling: Self.spaceCreationClo…`: As measured on Arc: after Create Space, the panel goes in one frame and the pager settles back from where it was.
- **`WindowLayoutController.updatePages`**, at `let space = WindowLayoutPage.space(model.selectedSpaceID)`: As Arc: the Library goes at once. The Space's page stays and settles back from a pull as the panel fades in over it. The fade starts first, as selecting lays the pages out again from here.
- **`WindowLayoutController.trackPull`**, at `model.beginSpaceCreation()`: As open-arch: the panel fades in as the fingers lift, where Arc's page holds for 70 ms before it cuts in.
- **`WindowLayoutController.fadeSpaceCreation`**: A fade that turns one still running back starts from as far as that one had got.
- **`WindowLayoutController.viewDidAppear`**, at `if event.type == .scrollWheel {`: A wheel's ticks have no phases, and a scroll view keeps those to itself: the pager gets them here.
- **`WindowLayoutController.viewDidAppear`**, at `holds.remove(.drag)`: A drag from the sidebar has ended by the time the pointer moves again.
- **`WindowLayoutController.setSidebarMode`**: The pointer is measured again in the new mode's regions, so a sidebar hidden from under it stays hidden, as Arc's did with the pointer left on the toggle.
- **`WindowLayoutController.endSidebarResize`**: As Arc: a sidebar let go while it previews as hidden hides, keeping the width it had.
- **`WindowLayoutController.leaveSidebarPreview`**, at `try? await Task.sleep(for: .milliseconds(200))`: Ody allows time to cross the gap between the row and the panel.
- **`WindowLayoutController.holdFloatingSidebarForWindowDrag`**, at `Task { [weak self] in`: AppKit hands the drag to the window server and may never deliver the mouse-up.
- **`WindowLayoutController.revealCurrentTab`**: As seen in Arc: a hidden sidebar comes out and goes again 3 s later, unless the pointer is over it then.
- **`WindowLayoutController.dismissSidebar`**: Ody's own, after open-arch: a tab opened from the Library leaves the panel away until the pointer asks for it.
- **`WindowLayoutController.updateWindowAppearance`**: As Arc's `BrowserWindow` and `MainWindowsManager`: the theme's `windowAppearance` resolved against the app's, else the app's. Arc's themes all leave it nil, so the window follows the app.
- **`WindowLayoutController.updateSpaceStyleEditorPopover`**: As Arc's sidebar: the editor hangs from its outer edge, level with the pointer, with no arrow.
- **`WindowLayoutController.derivedPresentation`**: Arc's order: a docked sidebar is locked; a hidden one floats while the pointer is in a hover region, while nothing is selected, while a permission prompt needs the address field it hangs from, and while the sidebar holds it. Ody's own, by the author's decision, after open-arch: the Library doesn't hide it as Arc's does, so a panel the pointer is still over comes back with the swipe out of the Library.
- **`WindowLayoutController.derivedPresentation`**, at `let editsTheme = model.spaceStyleEditor?.origin == .sidebar`: As Arc: the theme editor beside the sidebar brings it out and keeps it out.
- **`WindowLayoutController.derivedPresentation`**, at `return floating && (!holds.isEmpty || model.commandBar?.anchor != nil) ?…`: As seen in Arc: the bar over the sidebar's URL field keeps the sidebar out.
- **`WindowLayoutController.rereadPointer`**: SwiftUI reads hover on a pointer event, and what the pager moved under a resting pointer has had none.
- **`WindowLayoutController.updatePresentation`**, at `sidebarPresentation = new`: Animated where the window draws it: set in `withAnimation`, a repeated ⌘S at times drew the new layout outside the animation, and the sidebar jumped open.
- **`SpaceCreationFade`**: The Create a Space panel fading in over the window's Space's page, or out over the page it gave way to.
- **`SpaceCreationFade.panel`**: The panel fading out; nil while it fades in.
- **`SpaceCreationFade.pages`**: How far the pages and the theme have gone, each eased from 0 to 1.

### Peek

`Features/Peek/macOS/PeekView.swift` keeps these members. Brief 28 owns the rest of Peek.

- **`PeekView`**: Arc's Peek as measured: 80% of the content area's width by the height minus 23, centered 11 pt from the top; the docked sidebar stays live beside it.
- **`PeekView.body`**, at `HStack(spacing: 0) {`: As Arc: nothing is dimmed, over a page or over the Library; the opener's card fades instead.
- **`PeekView.body`**, at `let from = reduceMotion ? nil : sourceFrame`: As Arc's `performExpandedAnimation`: the top of the card, cut to the source's shape, sits on the source and springs to the card's place, the page keeping its size all the way. Reduce Motion and a card with nowhere to come from fade in place.
- **`PeekView.body`**, at `let fades = from == nil || (transition.dismissing.contains(page.id) && s…`: As Arc: opaque from its first frame on the way in; on the way out the card fades unless the source's picture takes its place.
- **`PeekView.body`**, at `controls`: As Arc's controls, which slide out from under the card's edge to 13 pt off it.
- **`PeekView.body`**, at `.allowsHitTesting(open)`: As Arc's host view, which takes no clicks on its way in or out.
- **`PeekView.panel`**: Arc's `ModalV2HostView` card. Its toolbar needs View ▸ Show Toolbar.
- **`PeekView.controls`**: As measured in Arc: 13 pt right of the panel at a 43.5 pt pitch.
- **`PeekView.controls`**, at `if model.canAddPeekToSplitView {`: Arc's third control, by its `ModalParentSplitState`: Create Split View on a lone tab, Add to Split View on a split with room.
- **`AnimatedProgress`**: Hands its content each frame's value of an animated number.
- **`PeekToolbar`**: The Peek's toolbar. In Arc a Peek's page sits in an ordinary window content controller, whose top bar is the window's own `TopBarPanelContainerView`, so it takes its page's colour, starts and fades as the window's toolbar does.
- **`ModalButton`**: Arc's `ModalButtonStyle`.
- **`Backdrop`**: An NSView, so it dims the engine's view too, which draws above SwiftUI's own layers.

### Little Ody

`Features/LittleOdy/macOS/LittleBrowserToolbar.swift` keeps these members. Brief 29 owns the rest of Little Ody.

- **`LittleWindowView`**: Every Little window draws the default theme, as Arc's, whose hidden Space has none.
- **`LittleWindowView.content`**, at `PageContentView(page: page, treatment: .little)`: As Arc's: the Little window's page has the docked layout too, which its DevTools' own shortcut reaches.
- **`LittleWindowView.content`**, at `LittleBrowserDownloadsTray(model: model).environment(\.colorScheme, colo…`: As seen in Arc: the cards follow the window's appearance, not the page's.
- **`LittleWindowView.content`**, at `.overlay(alignment: .topLeading) {`: As Arc's cards: they grow from 0.8 out of the window's edge and fade, in a tenth of a second.
- **`LittleWindowView.content`**, at `let scaleFade = AnyTransition.scale(scale: 0.8, anchor: .trailing).combi…`: As seen in Arc: a window from the menu has its tip at once, with its page.
- **`LittleBrowserToolbar.ink`**: As measured on Arc's bar: its greys are plain black or white, whatever the palette.
- **`LittleBrowserToolbar.body`**, at `WindowStandardButtonsView(zoomAction: { model.openInLittleDestination() …`: As seen in Arc: the green button moves the page out, as Open in does.
- **`LittleBrowserToolbar.field`**: As seen in Arc: the host sits midway between the chip and Copy URL, and both give way in a narrow window.
- **`LittleBrowserToolbar.field`**, at `Button {`: As Arc: the URL opens the command bar to edit it.
- **`LittleBrowserToolbar.profileChip`**, at `Image(systemName: "person.fill")`: Ody's own glyph: Arc draws the profile's icon here, and Ody's profiles have none yet.
- **`LittleBrowserToolbar.destinationInk`**: As seen in Arc: only the Space's name takes a colour, its own Space's in a light bar.
- **`LittlePermissionRequestView`**: Arc's `PermissionRequestDialogView`, which only its Little window shows: a card under the bar, in the window's palette, that only its buttons end.
- **`CardButton`**: As seen in Arc: each button stands on a line a point below it, and the pointer dims Allow in a dark card and pales it in a light one.
- **`LittleBrowserTip`**: Arc's `LittleBrowserNUXView`, in its `BrandBlue` whatever the appearance.
- **`WrappedLabel`**: As an AppKit label with a preferred maximum width: as wide as its longest line once wrapped there.

### The legacy split record

`BaseModels/SidebarSplitViewData.swift` held these members until brief 41. A split is one tab with several contents now, limited by `Tab.contentLimit`, and the record's shape lives on as `LegacySplit` in the reader of older data. The entries keep the names they had.

- **`SidebarSplitViewData`**: Arc's `SidebarSplitViewData`, on a sidebar item whose children are its tabs in pane order.
- **`SidebarSplitViewData.maxNumberSplit`**: Arc's `maxNumberSplit`.
- **`SidebarSplitViewData.itemWidthFactors`**: A pane's share of the split. As Arc stores them: none while the panes are equal, and a pane left out takes an equal part of what the others leave.
- **`SidebarSplitViewData.title`**: Arc keeps it as the split item's own `title`, not with this data.
- **`SidebarSplitViewData.icon`**: Arc's `customInfo.iconType`, kept as a Space's icon is: an SF Symbol's name or an emoji.
- **`SidebarSplitViewData.init`**: The factors as Arc writes them: a flat list of an item's ID and its factor in turn.
- **`SplitViewDropTarget`**: Arc's `ProposedDropTargetInfo`: what a tab dragged over the page would do, among the window's panes.
- **`SidebarRow`**: One visible row in a Space's sidebar list, with its nesting depth (16 pt per level) and folder state.
- **`SidebarState.presentedTabIDs`**: What a window shows with `tabID`: its split's tabs in pane order, or the tab alone.
- **`SidebarState.splitViewSpace`**: The Space a tab goes into a split in: its own, or for a Favorite the one shown.
- **`SidebarState.canAddSplitViewPane`**: As seen in Arc: a Favorite split takes no pane, its Add Tab… off.
- **`SidebarState.canMoveIntoSplitView`**: As seen in Arc: a tab dragged to the page of another Space joins the split there, leaving its own.
- **`SidebarState.takeIntoSplitView`**: As seen in Arc: a lone pinned tab or Favorite goes into a split as its own item, at the top of the Space's list, and a copy of it keeps its place. Returns the copy's ID.
- **`SidebarState.openInSplitView`**: As Arc's `presentSplitViewWindowContent` with `newPane`: the tab becomes pane `index`, the last when nil, of the anchor's split, whose panes are equal again as Arc resets them, or of a split made where a lone anchor was. `orientation` is for a split this makes; one the anchor is in keeps its own.
- **`SidebarState.replaceSplitViewPane`**: As seen in Arc: the tab takes the pane and its factor, and the pane's tab is a plain one again right after the split.
- **`SidebarState.removeFromSplitView`**: As Arc's `removeItemsFromSplitView`: each tab goes right after its split, without its factor.
- **`SidebarState.separateAllSplitViewChildren`**: Arc's Separate All Tabs: the tabs take the split's place in pane order.
- **`SidebarState.moveSplitViewPane`**: Arc's `movePanel`: a pane keeps its factor where it goes.
- **`SidebarState.restoreSplitView`**: A closed split again, with its ID and data, holding those of its tabs that are back.
- **`SidebarState.duplicateSplitView`**: As seen in Arc: a copy right after the split, with new tabs at the same addresses, its title, layout and sizes. Returns the new tabs' IDs.
- **`SidebarState.move`**: Move to ▸, the items in their order. As Arc's `moveItems` reads: pinned ones, folders among them, stay pinned at the end of the Space's pinned list, and the others go to the top of Today.
- **`SidebarState.resetSplitViewNameAndIcon`**: As seen in Arc: Reset Name and Icon clears both, and the cell shows the tabs again.
- **`SidebarState.renameSplitView`**: Ody's own: an empty title clears it, and the cell shows the tabs again.
- **`SidebarState.updateSplitView`**: Arc's `updateSplitView(_:modify:)`.
- **`SidebarState.remakeSplitView`**: A split that a move left with one tab, a split again where that tab is, around those of its tabs that are still beside it.
- **`SidebarState.dissolveSplitViews`**: As seen in Arc: a split left with one tab is that tab again, where the split was. One left with none goes, Arc's zombie split.

### Presentation views and native code

From `ContentSnapshotClient/ContentSnapshotClient.swift`, now `Features/Presentation/macOS/ContentSnapshotClient.swift`.

- **`ContentSnapshotClient`**: Arc's `ContentSnapshotClient`: pages' pictures kept in memory by page, for what shows a page that isn't drawn, as its tab switcher's cards. Observable: a new picture changes its page's `snapshot`. As in Arc it is handed the thumbnails the engine makes of a page, and a picture goes with its page.
- **`ContentSnapshotClient.maxCount`**: Arc's cache holds 20 pages and drops the one stored or read longest ago.

From `WindowContents/StatusTextView/StatusTextView.swift`, now `Features/Presentation/macOS/StatusTextView.swift`.

- **`StatusTextView.tertiary`**: Arc's `BaseTertiary` as its catalog has it, brighter than the words in a dark window and fainter in a light one.

From `TopBarColorClient/TopBarColorClient.swift`, split into `Features/Presentation/macOS/TopBarColorClient.swift`, `Features/Presentation/TopBarColorSample.swift`, `Features/Presentation/TopBarColorState.swift`, `Features/Presentation/TopBarColorCache.swift`.

- **`TopBarColorClient`**: Arc's `TopBarColorClient`: the colour for the toolbar over each page it shows, sampled from the top right corner of the page's thumbnails, and a cache by host for a page not sampled yet. Observable: a sample changes its page's `appliedColor`. A sample's components are kept as the thumbnail has them, which is in the colours of the display the page is on, and Arc's cache holds the same numbers. A colour handed out is in the colour space of the page's window, so the toolbar matches the page. LIKELY Arc's: which space it assigns isn't decoded, but its toolbar matches too.
- **`TopBarColorState`**: Arc's `TopBarColorState`.
- **`TopBarColorSample.distance`**: The Euclidean distance of the components, as Arc's.
- **`TopBarColorSample.convergenceDistance`**: About 2.2 of a channel's 255 steps.
- **`TopBarColorClient.appliedColor`**: The page's last sample, which its toolbar shows.
- **`TopBarColorClient.cachedColor`**: As Arc's `cachedColorForURL`: the last settled colour of a page on the host of this page's URL, for a toolbar whose page has no sample yet.
- **`TopBarColorClient.setTrackedPage`**: As Arc's `setTrackedContentIDs`, a toolbar at a time: `owner`'s toolbar shows `page` now, or none. A page that starts being shown is sampled 250 ms later, unless its colour is under half an hour old.
- **`TopBarColorClient.requestHeaderColorUpdate`**: As Arc's: asks the page for a thumbnail after `delay`. `requireConvergence` says whether the sample it gives must match the one before it to be cached.
- **`TopBarColorClient.process`**: As Arc's WebContent feature does with every thumbnail of a tracked page, whoever asked for it: the pixel at its top right, one row down, is the page's new sample. Its components are read as they are.
- **`TopBarColorState.receive`**: Arc's rule. Every sample is shown at once; whether it matches the one before only decides if it is cached or the page is asked again, 400 ms later and at most four times.
- **`TopBarColorClient.watch`**: Ody's own, as Arc's triggers aren't decoded: a tracked page is sampled 200 ms after a document finishes loading and 1 s after a navigation within one, near the delays measured in Arc. A document's load is known by the page loading when the navigation starts.
- **`TopBarColorCache.key`**: Arc's key: a hash of the URL's host as it is, so `www.` hosts and bare ones differ and the port doesn't count.
- **`TopBarColorClient.scheduleSave`**: Ody's own moment, as Arc's isn't known: once, 2 s after a colour is cached.
- **`TopBarColorCache.save`**: As Arc's: the 50 entries used last, in its defaults format, so the two apps' caches can be compared.

