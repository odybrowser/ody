# Navigation, find and site controls

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Back, Forward, Reload, zoom, Find in Page, the toolbar, the address in the
sidebar and the Site Controls popover act on the page in front: the selected
pane's page, or a Peek's while one is up, as in Arc.

## Where it lives

- `Features/Navigation/` holds `NavigationCommand`, the
  `NavigationController` that performs it on a `NavigationTarget`,
  `FindController` with one `FindSession` per page, `ZoomState` and the
  waiting navigations.
- `Features/Navigation/macOS/` holds the toolbar, the navigation buttons, the
  sidebar's address field, the Site Controls button and popover, the find
  field and `SiteSettingsController`.
- `PageChrome` gives those views the front page, its address and the copy
  actions. `StorePageChrome` answers it and `StoreNavigationHost` answers
  `NavigationHost`, both over the window's scope. `LinkCopying` writes the
  pasteboard.

`SiteSettingsController` stays native. It holds the front page and its
browser context and reads and writes ODK's `SiteSetting` values directly.
Phase 13B weighed a portable owner for its four rules and
[deferred it](../../decisions/feature-folders/README.md#what-stays-under-macos):
the rules are shorter than a copy of ODK's enums would be.

Its **Block Ads & Trackers** row calls the ad blocker's `SiteBlockingSwitch`,
which changes the exclusion and reloads the page. `NavigationController.reload`
is the one path for the reload button and the two refresh commands. It tells
`NavigationHost.reloaded`, which the ad blocker's reload nudge counts. The
[ad blocker](../ad-blocker/README.md) note has both rules.

## Blocked pop-ups

Chromium blocks a pop-up a page opens without a gesture and keeps it for the
tab. Ody says so in three places, all its own design, as Arc does not block:

- **A toast**, "Pop-up blocked" or the count, over the page when its count
  grows, with the same words announced to accessibility. It is raised only
  for the page it is shown over and only on an increase, so selecting a tab
  that has blocked pop-ups raises nothing.
- **A dot** on the Site Controls button, and the count as the button's
  accessibility value. The sidebar's address field keeps the button shown
  while the front page has a blocked pop-up.
- **A section** at the top of Site Controls, `BlockedPopupsSection`: one row
  for each blocked pop-up with its host and path, the full address as its
  tooltip, and Open. Under them the site's Pop-Ups and Redirects setting,
  for a page with an `http` or `https` address, unless the Settings section
  below already lists it. That section shows every setting the site has
  changed, so the row stands in one place and the two cannot disagree.

Open calls `Page.openBlockedPopup` and closes the popover. The engine opens
the pop-up as the page asked for it, so it arrives as any pop-up does: a
tab beside its opener or a Little window. The setting is the one Site
Settings holds, written through `SiteSettingsController.allowPopups`.

The [engine parity record](../../decisions/engine-parity/README.md#blocked-pop-ups)
has the contract, what it preserves and the live checks.

### What was checked and what was not

| Kind | What it covers | State |
| --- | --- | --- |
| Engine state | A pop-up without a gesture is blocked and listed, a click's own is not, Open opens the listed one with its opener and referrer, a navigation clears the list | Run on the live engine, in the engine parity record |
| Stub | The same list, from the stub page's "Open a blocked pop-up" button | Run through the model. The stub has no debugging port, so nothing drove its page |
| Native | The toast, the dot and the Site Controls section as drawn and as pressed | **Not verified.** The verification allowed reaches pages only, on both engines, in that phase and again on 2026-12-28 |

A page that blocks one pop-up three seconds after it loads, for the live
engine. Serve it from any local server and open it in a regular window:

```html
<title>Pop-up check</title>
<script>setTimeout(() => open("https://example.com/"), 3000)</script>
<button onclick="open('https://example.org/')">A click's own pop-up</button>
```

On the stub every page has an "Open a blocked pop-up" button that stands for
the timer. The steps, each with what should be seen:

1. Open the page and do not touch it. After three seconds a toast reads
   "Pop-up blocked" over the page and goes by itself. No tab opens.
2. The Site Controls button in the address field has a dot. With VoiceOver
   on, the toast's words were announced and the button's value is "1 pop-up
   blocked".
3. Reload and wait again. The toast shows once more and the count is 1, not
   2, as the reload cleared the list.
4. Select another tab and come back. No toast, and the dot is still there.
5. Open Site Controls. The first section is headed "Pop-up Blocked" and
   lists `example.com/` with Open, the full address as its tooltip, and
   below it Pop-Ups and Redirects for the site.
6. Press Open. The popover closes, `example.com` opens as a tab beside the
   page and is selected, and the dot is gone.
7. Reload, wait, open Site Controls and set Pop-Ups and Redirects to allow.
   Reload again: `example.com` opens by itself, with no toast and no dot.
   Set it back.
8. Press the page's button. `example.org` opens at once with no toast.
9. Repeat steps 1, 5 and 6 in a private window. The pop-up opens in that
   window.

## Waiting navigations

An address entered before a tab's page reaches a window waits in
`WaitingNavigations`, kept for the application with the request it waits on.
`WindowWaitingNavigations` is one window's view of it. The page's arrival,
its transfer to another window or its loss consumes the wait, so the address
loads once in whichever window gets the page. A closed tab's wait is dropped.

## Exercising it

The [feature owners](../feature-owners/README.md#exercising-it) note lists
the steps of the rehearsal that checked this and what they showed. Brief 41
removed the driver.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Navigation views and native code

From `WindowContents/FindInPage/FindInPageView.swift`, now `Features/Navigation/macOS/FindInPageView.swift`.

- **`FindInPageView`**: Arc's `FindInPageView`, as measured in its dark appearance.
- **`FindInPageView.shape`**, at `ShadowView(`: ARCUI's popover NSShadow: PopoverShadow, blur 5, 3 pt down.
- **`FindInPageView.inputText`**: Arc's `PopoverInputText`.
- **`FindInPageField`**: The bar's field, an AppKit one as Arc's: its keys as Arc's `FindInPageView` takes them.
- **`FindInPageTextField`**: On the responder chain while it is edited, with no validation of the Find items, so all of them are on, as Arc's bar leaves them. It answers `performFindCommand` ahead of the window: Find… selects the query, and the others go on to the window, so ⌘G and ⇧⌘G step through the matches while the query is typed.

From `PageToolbar.swift`, now `Features/Navigation/macOS/PageToolbar.swift`.

- **`PageToolbar`**: As Arc: the toolbar takes its colour from the page's top right corner.
- **`PageToolbar.key`**: Arc's key. LIKELY kept across launches as Arc's default is; one setting for every window, as seen in Arc.
- **`PageToolbar.initialColor`**: As Arc's toolbar when its page changes: the page's last colour, else its host's cached one, else white, until the page's next sample.
- **`PageToolbar.color`**: Ody's own with no page, where Arc's colours aren't known: the empty card shows through, under the window theme's inks.
- **`PageToolbar.pinned`**: As Arc's `TopBarPanelView`: 36 pt per pinned extension slot, showing the trailing pins that fit between the centred URL (at least 150 pt) and Site Controls.
- **`PageToolbar.centerPadding`**, at `HStack(spacing: 3) {`: The host is centred: Arc balances copy link with a second button after it.
- **`PageToolbar.centerPadding`**, at `Button {`: As Arc: the URL opens the command bar to edit it, rather than being edited in place.
- **`PageToolbar.body`**, at `.animation(.easeInOut(duration: 0.18), value: color)`: As Arc: a sample fades in; the colour a page's toolbar starts with doesn't.
- **`TopBarColorClient.startingColor`**: As Arc's toolbar when its page changes: the page's last colour, else its host's cached one, else white.
- **`SplitViewMenuButton`**: As seen in Arc: a menu at the pointer that opens an empty pane on a side of the page, as Add Split View does, and off while no tab is selected. Its ink and fills were measured over white and #111111.

From `SiteControlsView.swift`, which is gone. Its members are in `Features/Navigation/macOS/SiteSettingsSection.swift`, `Features/Navigation/macOS/SiteControlsView.swift`, `Features/Extensions/macOS/ExtensionsSection.swift`, `Features/Extensions/macOS/PinnedExtensionButton.swift`.

- **`SiteControlsView`**: Arc's Site Controls as open-arch E23 recorded it: the page's actions, the profile's extensions, the site's settings, each toggled between allowed and blocked in place, then whether the connection is secure and "…" for every setting of the site.
- **`SiteControlsView.body`**, at `if !isInternal {`: As Arc: none on its own pages.
- **`SiteControlsView.body`**, at `Button {`: As Arc: a button in either state, and nothing shows for a page without a certificate.
- **`SiteControlsView.body`**, at `Button("Clear Cache") { page?.reloadBypassingCache() }`: As Arc's Clear Cache: a reload from the network that deletes nothing.
- **`SiteControlsAppearance.body`**, at `content`: The native popover follows the window even when the sidebar uses light ink on dark or vice versa.
- **`PageActionsRow`**: Arc's row with its Boosts off: Share, Copy URL, Capture and Capture Full Page, which ⌥ turns into Capture in Portrait Mode. Share alone leaves the popover up, under its menu.
- **`PageActionTile`**: Arc's raised tile, where an extension's is flat.
- **`ExtensionsSection`**: Arc's section as measured (arc-extensions.md §8b, §9): the header, with "Manage" at its end while the pointer is over the section, then 48×32 tiles four to a row, 8 pt apart, and "+" for the Chrome Web Store.
- **`SettingsSection`**: Arc's section (arc-site-controls.md): "More" at the header's end while the pointer is over the section, the whole header opening every setting of the site; the site's changed settings, then Developer Mode, then Automatic Picture-In-Picture.
- **`ExtensionActionTile`**: An extension's tile with its pin on the corner: always for a pinned one, only under the pointer otherwise, as Arc shows it.
- **`ExtensionActionTile.body`**, at `.overlay {`: As seen in Arc's picker.
- **`PinBadge`**: Solid for a pinned extension, pale for one that isn't, as Arc draws them.
- **`SiteSettingRow.init`**: Arc draws every content setting with a gear.
- **`SiteSettingValue.isAllowed`**: As Arc: allowed for the session counts, asking doesn't.
- **`SiteSettingType.title`**: Chrome's names in title case, as Arc shows them.
- **`SiteSettingsController.keptSite`**: Ody's own Keep Site Active row, for an `http` or `https` page. It edits the profile's list of [sites Memory Saver keeps active](../page-lifecycle/README.md#sites-kept-active), the same list Settings shows, through the context of the tab in front.
- **`SiteSettingsController.Subject.id`**: The context's identity beside the engine's context, as the list is keyed by profile and an Incognito choice by context.

### Copying links

From `SharedWindowFeature/WindowModel+Pasteboard.swift`, which is gone. `LinkCopying` in `Features/Navigation/macOS/` keeps the rules. The members are named as they stood on `WindowModel`.

- **`WindowModel.copyCurrentURLs`**: As Arc's `copyCurrentURLs`: a Peek's page first, then several selected rows together, else the page in front as it is now, without its trackers and with its toast on that page. As Markdown, as seen in Arc: `[title](URL)` as plain text alone, the title as the page has it.
- **`WindowModel.copyCurrentURLAsQuote`**: As Arc's Copy URL as Quote up to where its Shared Quote service takes over: the quote, an empty line and the tracker-free URL with a text fragment, as plain text alone. Ody's own: the toast comes with this text, where Arc's waits for the service's link.
- **`WindowModel.copyURL`**: A split's pane from its bar and a tab's Copy Link. As seen in Arc, a tab that isn't shown gets no toast.
- **`WindowModel.copyURL`**: Site Controls' Copy URL, for the page the popover is on.
- **`WindowModel.canShare`**: As Arc's `canCopyItemURLs` for sharing, as seen there: a web address, and not this Mac's own.
- **`WindowModel.copyURLs`**: As Arc's `copyItemURLs`. As seen in Arc's Copy Links: one line each in row order, as plain text, with no toast. Ody's own, as Arc's wasn't seen: ⇧⌘C's toast for several sits on the page in front.
- **`WindowModel.copyAllLinks`**: As Arc's Copy All Links: `allRecursiveChildrenIDs` with an address, in the sidebar's order with nested folders and splits flattened, through `copyItemURLs` with its toast.
- **`WindowModel.copyInfo`**: As Arc's `copyArcInfo`, as seen there: its JSON object as plain text, keys sorted, with its toast. Ody's own: no `memberInfo` or `sentrySearchLink`, as Ody has no account or Sentry, and no `adkInfo`, which the engine doesn't report yet. An extension's entry is as Arc's field names suggest; none was seen.
- **`WindowModel.copy`**: As Arc's writer: one URL with no title as its `writeURL` does, a URL and the same as text; a title or several make plain text, line by line, and several with titles a Markdown list.

### Presentation views and native code

`Features/Presentation/macOS/StatusTextController.swift` keeps these members.

- **`StatusTextController`**: Arc's `StatusTextController`, one per page view: when the pill shows, widens and hides.
- **`StatusTextController.content`**: The last text, kept while the pill fades out.
- **`StatusTextController.container`**: The page's view, whose lower corners the pill sits in.
- **`StatusTextController.receive`**: As Arc's feed: the first change passes at once, later ones at most every 0.2 s, the latest winning.
- **`StatusTextController.receive`**, at `modifierFlags = NSEvent.modifierFlags`: A modifier released while another app was active sent no event.
- **`StatusTextController.update`**, at `visibility?.cancel()`: As Arc: shown or hidden 0.5 s after the last change, so a pointer crossing links shows nothing.
- **`StatusTextController.update`**, at `expansion = Task { [weak self] in`: As Arc: an address widens 1.5 s after it came, words at once; wide stays wide until the pill has hidden.
- **`StatusTextController.show`**, at `withAnimation(.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.25)) {`: AppKit's default animation, which Arc's fade leaves as it is.
- **`StatusTextController.willShow`**: Arc's `status-pill-mouse-avoidance-enabled`, off in its binary and on from its flag service.
- **`StatusTextController.avoidPointer`**: As Arc's rule: each zone is the pill's place at that side grown by 10 pt, and a pointer in both, under a wide pill, moves nothing.
- **`StatusTextController.outcome`**: As Arc: the engine's text read back as an address, elided or not.

### Navigation rules

From `ARCFoundationBase/URL+TextFragment.swift`, now `Features/Navigation/URL+TextFragment.swift`.

- **`URL.withTextFragment`**: Arc's link to a quote, built as its app does and not by Chromium's generator: the whole text up to ten words, else its first and last five, in place of the URL's own fragment.

From `ARCFoundationBase/URL+TrackingRemoval.swift`, now `Features/Navigation/URL+TrackingRemoval.swift`.

- **`URL.TrackingRemovalResult`**: Arc's `URL.TrackingRemovalResult`.
- **`URL.withTrackingRemoved`**: Arc's `withTrackingRemoved`, with its lists. The URL is put together again from what is left of its query even when nothing was a tracker, so it can come back spelled differently (`%2B` as `+`), as Arc's does.
- **`URL.removedPath`**, at `components.path = path`: As Arc: the escaped path into `path`, which escapes it again.

### Files outside the feature folders

From `ARCFoundationBase/ZoomState.swift`, which is gone.

- **`ZoomState`**: Arc's `ZoomState`: a cursor on Arc's own presets, Chromium's list but with 0.33 and 0.67 for a third and two thirds.
- **`ZoomState.init`**: The preset nearest to the factor, the first on a tie, as Arc's.

From `SharedWindowFeature/WindowModel+Zoom.swift`, which is gone. `NavigationController` keeps the zoom rules.

- **`ZoomActionType`**: Arc's `ZoomActionType`.
- **`WindowModel.canZoom`**: Arc's cursor is set from each zoom change the engine reports, so it is read here from the page's zoom as it is now. The Peek before its tab's page, as Copy URL.
- **`WindowModel.zoom`**: As Arc's: the next preset, or 100 % with the pinch undone, and its toast on the page, from a key or the menu.

From `WindowContents/FindInPage/FindInPage.swift`, which is gone.

- **`FindInPage`**: Arc's `FindInPage`: the find bar of one shown page, kept as Arc keeps it on the page's `WindowContent`, so each split pane and a Peek have their own and a hidden tab keeps its bar.
- **`FindInPage.State.url`**: As Arc, any change of the page's URL closes the bar, and a reload keeps it.
- **`FindInPage.State.focusesField`**: As Arc's `FocusFindInPage`: the field takes the keyboard once the bar is shown.
- **`FindInPage.maxPrefillLength`**: Arc's prefill limit in `beginFindInPage`.
- **`WindowModel.beginFindInPage`**: As Arc's `beginFindInPage`: the user's selection on one line becomes the query when it is short enough, and its matches are only highlighted; else an open bar keeps its text, or a closed one takes the window's last query, which is searched again and so steps to the next match.
- **`WindowModel.useSelectionForFind`**: As Arc's Use Selection to Find: the selection as it is, with the keyboard left on the page.
- **`WindowModel.dismissFindInPage`**: Esc and ✕ give the keyboard back to the page, as in Arc; a navigation doesn't.

Return to the [feature inventory](../README.md).
