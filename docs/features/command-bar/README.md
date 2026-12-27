# Command bar and history

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

One bar types every address and search, as in Arc. ⌘T, ⌘L, a click on the
toolbar's URL, the sidebar's New Tab row and a new window all open the same
card. It is drawn in the browser window, 766 pt wide and centred on the whole
window, with five 50 pt rows showing before the list scrolls. Its top is
169.5 pt above the window's middle, however many rows it has. Esc or a click
on the page area closes it and leaves nothing behind. A click on the sidebar
leaves it open, as in Arc.

The field takes the keyboard a turn after it is made. When SwiftUI has not
put it in the window by then, seen when the bar opens right after a split
forms, it takes the keyboard as it joins the window. Before, that one attempt
was lost and the page under the bar kept the keys.

A click on the sidebar's URL field, shown while the toolbar is hidden, opens
the bar over that field instead, as Arc does. The card starts at the field's
left edge, 2 pt above its top, and is as wide as the widest of the field,
350 pt and the text with 110 pt around it, up to 720 pt and to 80 pt from the
window's right edge. Its header is 50 pt in the field's 13 pt text with no
hairline under it, its rows leave out their addresses, and its bottom stays
24 pt inside the window. A floating sidebar stays out while this bar is open.
Arc's look for a bar with no text and no rows, the field's own fill at the
field's width, isn't built.

Under the prompt of a split's empty pane the field opens a new tab's bar, as
seen in Arc: Return opens a tab of its own and the pane goes unfilled. Escape
from it drops the empty pane with the bar, Ody's own by the author's choice:
Arc leaves the empty pane standing there.

The card and its text go by the app's light or dark, as Arc's do, not by the
theme's content. The card is near-white or near-black and about 90% opaque, so
the theme behind tints it. Titles are black or white at 80%, "Switch to Tab" at
33% and the prompt at about half. Only the chosen row takes the theme: it is
filled with the palette's `focus` under white text, its favicon on a white
tile and its arrow in `focus` on another. Whether Arc blurs what lies behind
the card isn't known; Ody doesn't.

- **⌘T** opens it empty and makes no tab: Return makes one, at the top of the
  Space's unpinned tabs, and selects it. The sidebar's New Tab row is
  highlighted while the bar is up.
- **⌘L** and the toolbar's URL open it with the front page's full URL selected,
  a Peek's included, and Return loads the current tab. As seen in Arc the URL
  isn't searched for: the rows are the empty bar's, before and after the field
  is cleared, until something is typed. Over a JavaScript dialog ⌘L does
  nothing. With no tab selected it acts as ⌘T.

A JavaScript dialog that arrives while the bar is open is drawn over it and
takes the keys, as Arc's bar opens behind a dialog; the bar has them back when
the dialog is answered. ⌘T itself waits while a dialog is up, as the window's
other commands do in Ody. Ody's own: the bar closes when the window's selected
tab or Space changes under it, as with ⌘W or ⌘Y, so it never acts on a tab it
wasn't opened for.

## Rows

Chromium's omnibox answers what is typed. Core runs upstream's
`AutocompleteController` with the default omnibox providers for the window's
profile, as ArcCore's browser does, and each start gets its own result
callback, so a quick Return never acts on an earlier input's results. A start
made before the profile has loaded waits for it.

Chromium's combined result holds at most 8 matches, 10 when they are all
searches. As ArcCore's result does, Core's also carries every provider's own
matches, and ODK passes them on as additional matches, as ADK does, without
the ones Chromium only kept from its previous answer. As in ArcCore's Chromium,
the history quick provider offers 10 matches where upstream offers 3; Core sets
that with a Chromium feature parameter rather than a patch. So a query lists up
to ten history rows and 13 rows were reached, as measured in Arc.

ODK keeps the kinds ADK keeps: typed URL and search, history, past searches,
search and navigation suggestions and other engines. Chromium's open-tab,
bookmark and calculator matches are dropped; Arc never shows them.

Open tabs come from Ody's sidebar instead, as Arc's sidebar gives them, and
never the selected tab. A tab needs an address, its live page's or else its
saved one; its title doesn't matter.

- **With text typed**, as Arc's sidebar provider, only when the bar makes a new
  tab: the Space's own tabs and Favorites whose title or whole URL
  holds the text. A tab and the history entry of its page are one row, the
  tab, at the better of their two places. A tab of another Space isn't
  offered, so its page shows as history.
- **With nothing typed**, as Arc's null state, the same list from ⌘T and ⌘L:
  this window’s tabs and Favorites across Spaces in the context, then the profile's
  most visited sites, at most four rows and one for an address. From ⌘L the
  current page is the first of the four, and a tab is listed as a page, since
  Return loads the current tab. An empty Site Search has no rows. Arc can add
  its onboarding links, which Ody doesn't have.

The most visited sites are Chromium's `TopSites` for the profile, read as
ArcCore's `getTopSitesFromHistory:` reads them. Chromium builds that list
shortly after launch and again at most hourly, from pages reached by typing, so
a new site shows late, and an incognito profile has none. Its prepopulated
Chrome Web Store entry is left out, as Arc leaves it out.

Each row is one line: the icon, the title, then "— host/path" for a page,
"Switch to Tab ➜" for a tab, or the shortcut chip on the right for a command. A
tab of another Space names its Space there instead, and Return switches to it in
its Space. As seen in Arc, ⌘L's current page row shows only its title, and the
field shows its favicon in place of the symbol, kept over the cleared field. A
most visited site shows the favicon Chromium stored for it.

## Commands

As Arc's Type Travel, command rows appear in both ⌘T and ⌘L whenever text is
typed outside Site Search, never on an empty query. They come from two sources:

- **The main menu.** Tagged items in `Features/Commands/macOS/Menus/` carry
  Arc's command ID, SF Symbol, trigger phrases, optional title override and
  optional ranking bump.
  Opening the bar snapshots each item validated against the responder chain,
  omitting disabled items as Arc does. Running one closes the bar and sends the
  item's action through `NSApp.sendAction(_:to:from:)`.
- **Built-in kinds.** Settings panes (`Open Settings`, `Open Profile
  Preferences`, `Edit Keyboard Shortcuts`, …), Chromium settings (`Open Search
  Settings`, `Open Password Manager`), `Open Air Traffic Control`, parametric
  Space rows (`Switch to ‹Space›`, `Move Tab to ‹Space›` with a Space capsule),
  installed extensions, current-tab actions (rename, duplicate, reset,
  favorite), mute/unmute all tabs, split-view orientation conversion, and live
  Undo/Redo.

A command matches when every space-separated query word appears in its cached
word tokens (unordered), or when any of its searchable properties (title or
trigger phrases) contains the whole lowercased query, matching Arc 1.174.3.
Commands join ASE2 ranking with archetype 104, `hotWords` matching,
`typeTravelCandidateBump`, per-profile usage counts and last-used dates in
`command-bar.json` (last 15 runs), and Arc's three Type Travel boosts:
`exactHotWord` (score 15, weight 100), `typeTravelPrefixForLongQuery` (query of
3+ characters starting a property; score 3, weight 40), and
`recentlyUseTypeTravel` (run more than once in the profile; score 3, weight 15).

## Ranking

With nothing typed nothing is scored, as in Arc. Each window keeps when it
last showed a tab and when a tab was made through it, as Arc's windows do. The
list is built in Arc's order:

1. from ⌘L, the current page;
2. the tabs with such a date, latest first, by the last showing or else the
   making;
3. the remaining tabs open on a most visited site's exact URL, in the sites'
   order;
4. the rest, by when they were last selected in any window;
5. the most visited sites that aren't a row yet.

A window stamps a tab it shows by a selection, a Space switch included, and each
minute the one it is showing unless the window is fully hidden; the tab itself
is stamped with it. A pinned tab that is closed loses when it was made.

Ody's own here, because Arc's isn't known or its sources are missing:

- the tab that takes a closed tab's place isn't stamped until the minute
  passes: Arc's code reads as if it were, and Arc's bar showed it wasn't;
- a tab moved or dropped into a window isn't dated as made there, and a tab
  never selected comes last: Ody's tabs have no creation date;
- the dates are restored with the window and dropped when their tab is gone;
- the arrow beside a Space's name;
- the bar asks the profile for its most visited sites, their favicons and its
  site engagement each time it opens or changes profile, and shows what the
  last answer held until the new one arrives: when Arc refreshes isn't known;
- over a Peek the current page is the Peek's;
- a Little Ody bar lists the most visited sites too.

With text, the rows are ranked with Arc's own scorer, ASE2, and its
compiled-in weights. Every row gets all of ASE2's features, each is normalised
over the query's rows, and the categories are weighted: kind 35, Chromium's
rank and relevance 25, recency 15, saved-ness 15, visit and typed counts 10,
text match 2. An additional match has no Chromium rank and takes ASE2's
default, 11. Boosts join the weighted mean:

- a tab shown in the last hour;
- a tab or page whose URL starts with what was typed, and a search suggestion
  or past search that does;
- a tab or page whose URL is what was typed;
- a tab or page on a bare host that starts with it, more when it is exactly
  it;
- Chromium's first search row for a search operator such as `site:example`.

After the sort, as Arc does:

- a stale tab at the top yields to the Chromium row below it,
- a history row gives its place to the open tab of its page,
- the row picked for the same query in the last 24 hours goes first,
- the typed search is no lower than second, and first for a search operator;
  a typed URL of four characters or more is first,
- a query with a space and no URL puts the typed search first.

The list ends at 15 rows, the limit Arc's bar gives ASE2.

Ody's own, because Arc's isn't known:

- the text matcher (prefix, word start, inside a word);
- two boosts are narrower than ASE2's code reads, to match the orders Arc
  showed: the typed search gets no search boost, and a navigation suggestion
  none for its bare host;
- the place a picked row is promoted to, the top;
- `mostVisitedRank` is a navigation row's place in the profile's most visited
  sites, counted from 0 and matched on the URL as the rows show it;
- `siteEngagementScore` is Chromium's engagement score for the row's host, as
  Arc keys it, the highest when a host has several origins;
- global site rank, which Ody has no source for, keeps ASE2's default, which
  is how Arc ranks a query without it.

Both read Chromium through Core as ArcCore does: `TopSites` and
`SiteEngagementService::GetAllDetails` for HTTP and HTTPS origins. A row
without either keeps ASE2's defaults, 20 and 0.

ASE2 can also keep the current page off the top; in Arc it stayed first, so Ody
leaves that out. A tab's recency is when it was last selected, as Arc's.
Chromium records a page's last visit only to the hour.

The picks are kept per profile in `command-bar.json` in the data directory, as
Arc keeps them. Ody's own: picks older than 24 hours no longer count and are
dropped, and so are the picks of a profile that is gone.

## Typing and Return

- **Inline completion** selects the top row's untyped rest. There is none
  after a deletion, with the caret before the end, or while an input method
  composes. Moving the caret or selecting text keeps the query; the next edit
  uses the visible text. A later completion can refresh the field only if the
  selection reaches its end.
- **Arrows** move the selection and fill the field: a search with its untyped
  rest selected, a page with its URL, a tab with what was typed. Ody's own: the
  highlight stays on its row when a later answer re-ranks the list, and a page
  row of the empty bar fills its URL as a history row does.
- **Return** opens the selected row once Chromium has answered what is typed.
  A tab is switched to, with no new tab and no reload. ⌘Return opens a new tab
  in the background, ⇧Return is plain Return. From ⌘L, ⌘Return doing the same
  is Ody's own; Arc's wasn't tested. ⌥Return from ⌘T opens the row in a
  [split](../split-view/README.md) beside the current tab, as Arc's does; from
  ⌘L it is plain Return, Ody's own.
- **⇧⌦** deletes a past search; a page from history stays, as in Arc.

## Search and history

Each profile has its search engine, Chromium's list for the region, and
whether the engine suggests as you type, in Settings ▸ Profiles. Search
Settings… closes Settings and opens Chromium's search engines page as Arc does:
a new tab at the top of a Space of that profile, in a window showing one, else
in the frontmost window, which moves to one. A profile with no Space gets no
page.

**View History ⌘Y** in the Archive menu opens Chromium's History page in a new
tab at the top of the Space, for the Space's profile. Deleting a page there
removes it from the bar too.

## Site Search

As Arc, Ody adds Arc's 19 popular site searches (YouTube, Wikipedia, GitHub,
Google Drive and the rest) to Chromium's search engines with their colours:
once for every profile the first time Ody runs, and to each profile made after.
A removed one stays gone. They are edited on Chromium's search engines page.

When what is typed starts an engine's keyword ("you", "YouTube",
"youtube.com"), the field offers "Search YouTube" with a Tab key cap; the
shortest keyword wins, and the highlighted row doesn't change it. Tab or a
click on it enters Site Search: the engine's name in a pill of its colour, an
empty field, and Chromium in keyword mode for that engine, so the rows are the
search for the text and past searches on that engine. Return, ⌘Return and ⌘L
open the engine's results as any row does.

- **Backspace** at the field's start leaves, putting back what was typed before
  Tab, with the caret after it.
- **Esc** leaves and clears the field; a second Esc closes the bar.
- **Tab** with an empty query leaves; with a query it does nothing.

The pill and the highlighted row take the engine's colour by Arc's rule, looked
up each time a Site Search is entered and never cached:

1. **Arc's table.** An engine Chromium didn't ship gets the colour of the
   popular site search with the same URL, else of the first one whose host its
   own host is or is under. So a YouTube engine on `www.youtube.com` is red
   whatever its template, and one on `youtube.com` isn't. The colour is drawn
   as it is, read as Display P3 as Arc reads it.
2. **The site's favicon.** Otherwise the profile's history is searched for the
   engine's host, and the newest page's stored favicon gives its dominant
   colour: ColorThief's quantizer over every tenth pixel, the first of five
   colours that isn't nearly black, darkened by 0.15 of HSL lightness. It
   arrives a frame after the pill. The pill is drawn in the `focus` colour of
   the theme that colour generates, light or dark by the app's appearance. The
   history search matches words, so a host can find another site's page, as in
   Arc.
3. **Neither.** The window theme's `focus`.

The pill has continuous 12 pt corners and a shadow in its colour. The pill,
text and icon change in one frame; the bar bounces whenever a Site Search is
entered or left, a dip to about 0.988 of its size and back in 0.2 s. On entry
a block of the colour behind the card blurs out over 1.2 s, starting when the
colour is known.

| Layer | What it holds |
| --- | --- |
| UI | The pill, the scoped row, the bounce and the glow, with the theme generator that window themes use; the quantizer (`DominantColor`), the darkening and the choice of page and icon |
| ODK | The table lookup on `SearchEngine`, and a profile's history search and stored favicon on `BrowserContext` |
| Core | Chromium's history text search and favicon service for a profile |

Not done yet, as later slices: the pill's menu (remove, change, manage),
Space as a trigger, and an empty scope's recent searches.

Not done yet, as a later slice: the onboarding rows.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Command bar views and native code

From `CommandBar.swift`, which is gone. Its members are in `Features/CommandBar/macOS/CommandBarView.swift`, `Features/CommandBar/macOS/CommandBar.swift`, `Features/CommandBar/macOS/CommandBarField.swift`, `Features/CommandBar/macOS/CommandBarRowView.swift`.

- **`CommandBar`**: Arc's command bar: one card for ⌘T, ⌘L, the toolbar's URL and the sidebar's New Tab row.
- **`CommandBar.Destination`**: As Arc's `CommandBarDestinationType`.
- **`CommandBar.Action`**: As Arc's `CommandBarSelectionOptions.Action`.
- **`CommandBar.Row`**: One of Chromium's matches, one of the profile's tabs, a page of the empty bar, or a Type Travel command.
- **`CommandBar.Row.id`**: As ASE2's `DedupKey`: a search by its text, a page by its readable URL, a tab apart from its page, and a command by its ID.
- **`CommandBar.ScopeColor.isFromTable`**: Arc's `isFromAutoActivatedList`.
- **`CommandBar.anchor`**: As Arc's `overCommandBarPlaceholder`: the sidebar's URL field the bar opened from, in the window, which it then covers; nil from ⌘L, ⌘T and the toolbar, whose bar is centred.
- **`CommandBar.currentURL`**: The page ⌘L edits. Its address fills the field, selected, and as seen in Arc isn't searched for: the rows stay the empty bar's until something is typed.
- **`CommandBar.text`**: What the user typed; the field may show more.
- **`CommandBar.scope`**: As Arc's `scopedSearchType`: Site Search, where Chromium searches only this engine.
- **`CommandBar.scopeColor`**: As Arc's `scopedSearchColor`: nil until the Site Search has one, and for good when it has none.
- **`CommandBar.textBeforeScope`**: The text typed before Site Search, which Backspace puts back.
- **`CommandBar.rows`**: Ranked once for each change of the text, of Chromium's answer and of the Space's tabs.
- **`CommandBar.selectedKey`**: Ody's own: the highlight stays on its row when results change; Arc keeps a numeric position.
- **`CommandBar.showsPrefill`**: ⌘L's address stays in the field through caret moves, until the text is edited.
- **`CommandBar.suppressesInline`**: Chromium's rule: no completion after a deletion, unless the selection is a caret at the end, or while an input method composes, until the next typing.
- **`CommandBar.selection`**: The user's selection in the field, in UTF-16 code units.
- **`CommandBar.acceptedText`**: Caret movement preserves the displayed text without changing the query, as Arc does.
- **`CommandBar.usesPicks`**: Off in an incognito window, which neither applies the profile's picks nor records its own, as seen in Arc.
- **`CommandBar.currentPage`**: As Arc's `WindowData.currentItem`, the empty bar's first row from ⌘L.
- **`CommandBar.pendingReturn`**: As Arc's `pendingSelection`: Return pressed before Chromium answered the text, with its modifiers.
- **`CommandBar.field`**: As Arc's field: ⌘L's URL all selected until the first edit or arrow; the typed text with the top row's completion selected after it; on another row, a search's text with the untyped rest selected, a page's URL, or for a tab the typed text. Ody's own, as Arc's wasn't seen: a page row of the empty bar fills its URL too.
- **`CommandBar.contents`**: In the suggestion's own units: an equivalent prefix can be shorter or longer than what was typed.
- **`CommandBar.completion`**: Chromium's for its default match; for a tab, the rest of its readable URL, as Arc completed "loc" to an open tab's "localtest.me:8795/…".
- **`CommandBar.edit`**: `selection` is the field's, in UTF-16 code units.
- **`CommandBar.selectText`**: The user moved the caret or selected text without an edit.
- **`CommandBar.siteSearchHint`**: As Arc's "Search YouTube · Tab": the typed text, not the field's, starts an active engine's keyword. The shortest keyword wins, then the engines' order.
- **`CommandBar.pressTab`**: As Arc's Tab: into the hinted Site Search with an empty query, or out of Site Search while its query is empty.
- **`CommandBar.loadScopeColor`**: As Arc's reducer on entering a Site Search: its table's colour at once, else the favicon's when it comes.
- **`CommandBar.leaveScopeBackward`**: As Arc's Backspace at the field's start: out of Site Search, the text from before it joined to the query and the caret between them.
- **`CommandBar.cancelScope`**: As Arc's Escape: out of Site Search with the field cleared. False outside it.
- **`CommandBar.deleteSelectedRow`**: As Arc's ⇧⌦: a past search goes, while a page from history stays.
- **`CommandBar.submit`**: As Arc from ⌘T: ⌘ opens a new tab in the background, ⌥ one in a split beside the current tab; ⇧ is plain Return. From ⌘L, where Arc's ⌘Return and ⌥Return weren't tested, ⌘ does the same and ⌥ is plain Return, as Ody's own.
- **`CommandBar.rank`**: As Arc: with nothing typed, ⌘T and ⌘L share the empty bar's list, ⌘L's with its current page first and its tabs as pages; an empty Site Search has no rows. With text, open tabs only when the bar makes a new tab, as Switch to Tab. Commands show for non-empty queries in both ⌘T and ⌘L outside Site Search. In Site Search only the engine's search for the text and its past searches, as Arc's `isEligibleInSiteSearch`.
- **`CommandBar.rank`**, at `lastSuggestedText = output`: Arc removes duplicate outputs before checking the selection, so a rejected completion isn't replayed.
- **`BrowserContext.siteSearchDominantColor`**: As Arc's `siteSearchDominantColor`: the dominant colour of the favicon of the newest page the history search finds for `host`, darkened. Nil without such a page, icon or colour. Asked each time, as Arc keeps no cache.
- **`CommandBarView`**: Measured in Arc: a 766 pt card centred on the whole window, its top 169.5 pt above the window's middle (270 pt down an 879 pt window, 256.5 down an 851 pt one), five 50 pt rows showing before the list scrolls.
- **`CommandBarView.Presentation`**: As seen in Arc: a Little window's bar is narrower and has a ✕, and before the window has a page the bar is the whole window.
- **`CommandBarView.anchoredWidths`**: Arc's `CommandBarConstants`: a bar over the sidebar's URL field is at least `searchResultsMinimumWidth` and at most `maxWidth` wide.
- **`CommandBarView.themeFocus`**: The window theme's `focus`, which Arc's bar draws a Site Search without a colour in.
- **`CommandBarView.sidebarWidth`**: How much of the window's left the sidebar covers, where a click leaves the bar open, as seen in Arc.
- **`CommandBarView.body`**, at `.onChange(of: bar.scope != nil) { _, _ in`: As Arc: the bar bounces whenever it enters or leaves a Site Search.
- **`CommandBarView.body`**, at `.onChange(of: bar.scopeColor) { _, color in`: As Arc: the glow plays on entry once the colour is known, so a favicon's starts when it arrives.
- **`CommandBarView.anchor`**: As Arc's constraints for `overCommandBarPlaceholder`, with what was measured there: the card starts at the field's left, 2 pt above its top, and is as wide as the widest of the field, 350 pt and the text with 110 pt around it, up to 720 pt and to 80 pt from the window's right.
- **`CommandBarView.scopeFocus`**: What Arc draws the pill and the scoped row in: its table's colour as it is, a favicon's colour as the `focus` of the theme that colour generates, and the window theme's `focus` without either.
- **`CommandBarView.card`**: As measured on Arc 1.174 over three themes, light and dark: the card and its inks go by the app's appearance, not the theme's, and only the chosen row takes the theme, its `focus`. Over the sidebar's URL field, as measured on Arc 1.168: a 50 pt header in the field's 13 pt, its text 1 pt further from the icon, no hairline, rows without their addresses, 10 pt under them, and the card's bottom at least 24 pt inside the window.
- **`CommandBarView.anchored`**, at `SiteSearchPill(name: scope.name, color: scopeFocus)`: As measured in Arc: 13 pt from the icon, the field 11.5 pt after it.
- **`CommandBarView.anchored`**, at `if let chosen, chosen.isPage, let favicon = favicon(for: chosen) {`: As seen in Arc: the field shows the current page's favicon, and keeps it over the cleared field.
- **`CommandBarView.anchored`**, at `Rectangle()`: A hairline 12 pt in from the card's sides, 6 pt above the first row's fill.
- **`CommandBarView.card`**, at `.modifier(`: As Arc: `CommandBarConstants.cornerRadius` and the floating bar's shadow; the window's own where the bar is the window.
- **`CommandBarView.fieldIcon`**: As measured on Arc: the magnifier stays while the chosen row is an open tab or a command.
- **`CommandBarInk`**: Black over Arc's light card and white over its dark one, at the alphas measured there.
- **`CommandBarRow.focus`**: As Arc: the chosen row is filled with the theme's `focus`, or a Site Search's colour, under white text.
- **`CommandBarRow.box`**, at `Image(nsImage: favicon).resizable().scaledToFit()`: As Arc: the chosen row's favicon sits on a white tile.
- **`CommandBarRow.box`**, at `Text(tab.spaceName ?? (tab.isSplitView ? "Switch to Split View" : "Switch to Tab"))`: As Arc: a tab of another Space names its Space.
- **`SiteSearchPill`**: Arc's pill: 24 pt high with continuous 12 pt corners, its name in white, and an `NSShadow` of blur 8 one point down in its colour at 0.3, which is a SwiftUI radius of 4.
- **`CommandBarBounce`**: Arc's `arc_commandBarBounce`: a spring of damping ratio 0.9 and response 0.7 toward a scale of 0.95, cut off after 0.1 s and played back, so the bar dips to about 0.988. `count` runs linearly from one bounce to the next.
- **`SiteSearchGlow`**: Arc's glow on entering a Site Search: the colour as it is, behind the card and of its size, blurring out.
- **`SiteSearchHint`**: As measured in Arc: "Search YouTube" with a 30 × 24 pt "Tab" key cap; a click enters Site Search as Tab does.
- **`displayP3`**: Arc reads its table's hex colours as Display P3: its YouTube red measures #FF0000 in the display's own space.
- **`CommandBarTextField`**: As Arc's `commandBarUndoManager`: the bar's typing has its own undo steps, apart from the window's.
- **`CommandBarField`**: An AppKit field, which a SwiftUI one can't be: it takes focus over a web page, selects an inline completion and reports the caret, the arrow keys, Return, Esc, Tab, Backspace at its start and ⇧⌦.
- **`CommandBarField.isUnderDialog`**: As Arc: a JavaScript dialog keeps the keys while the bar is open behind it.
- **`CommandBarField.style`**: The card's light or dark is the app's, which the field's own colours must follow; the prompt as measured on Arc.
- **`CommandBarField.updateNSView`**, at `guard editor?.hasMarkedText() != true else { return }`: An input method's marked text is the field's until it is committed.
- **`CommandBarField.Coordinator.shown`**: What the field shows, with the user's selection in it.
- **`CommandBarField.Coordinator.isShowing`**: The field is being written here, so its selection changes aren't the user's.
- **`CommandBarField.Coordinator.deleting`**: Chromium's rule for a deletion: the text got shorter and the caret didn't move forward.
- **`CommandBarField.Coordinator.Selector`**: ⌘Return and ⌘Enter on the keypad.

From `CommandBarActions.swift`, now `Features/CommandBar/macOS/BuiltInCommandActions.swift`.

- **`TypeTravelMenuInfo`**: Metadata Arc's nib attaches to a `MainMenu` item to expose it as a Type Travel command.
- **`SettingsPane`**: Settings panes reachable by command, in `SettingsWindowController`'s tab order.
- **`CommandAction`**: One command row in the command bar, matching Arc's `ASE2.TypeTravelCandidate` (tagged menu items plus built-in dynamic kinds).
- **`CommandAction.searchableProperties`**: Lowercased title and trigger phrases, as Arc's `TypeTravelSearchableProperty.lowercaseQuery`.
- **`CommandAction.tokens`**: Space-separated words across `searchableProperties`, as Arc's cached token set.
- **`CommandAction.matches`**: As Arc's `TypeTravelClientImpl` (1.174.3): either every query word is in the candidate's token set (unordered), or any searchable property contains the whole lowercased query as a substring.
- **`CommandBarActions`**: Builds a per-window snapshot of enabled commands (tagged `MainMenu` items plus built-in kinds), matching Arc's `TypeTravelMainMenuSnapshot` and `TypeTravelClientImpl`, which omit disabled items.
- **`CommandBarActions.builtInActions`**, at `actions += [`: Settings panes, as Arc's `openPreferencePane` and direct Settings shortcuts.
- **`CommandBarActions.builtInActions`**, at `if model.sidebarContext == .global, model.spaceCreation == nil {`: Spaces (focus / move), in global windows only.
- **`CommandBarActions.builtInActions`**, at `if model.sidebarContext != .incognito {`: Extensions, omitted in incognito windows as Arc's Extensions menu is.
- **`CommandBarActions.builtInActions`**, at `if let tabID = model.selectedTabID, !model.isLittle {`: Current-tab actions.
- **`CommandBarActions.livePages`**: Audio across all windows.
- **`CommandBarActions.builtInActions`**, at `if model.presentedTabIDs.count > 1, let tabID = model.selectedTabID,`: Split View orientation conversion.
- **`CommandBarActions.builtInActions`**, at `if let undo = model.window?.undoManager {`: Live Undo / Redo from the window's undo manager.

### Command bar rules

From `CommandBarRanking.swift`, which is gone. Its members are in `Features/CommandBar/CommandBarPicks.swift`, `Features/CommandBar/TextMatch.swift`, `Features/CommandBar/RankingOrder.swift`, `Features/CommandBar/RankingWeights.swift`.

- **`CommandBarRanking`**: Arc's ASE2 ranking with its compiled-in constants (Arc 1.172.2): every row gets all of ASE2's features, each is z-normalised over the query's rows, categories are weighted means, and boosts join the final weighted mean. Features Ody has no source for keep ASE2's defaults, which normalise to 0, as in an Arc query without such rows.
- **`CommandBarRanking.Page`**: A row of the empty bar that opens an address: ⌘L's current page and tabs, and a most visited site.
- **`CommandBarRanking.Page.tab`**: The tab whose favicon the row shows; a most visited site shows its profile's stored one.
- **`CommandBarRanking.Page.isCurrent`**: ⌘L's first row, its title alone as seen in Arc.
- **`CommandBarRanking.ProfileState`**: As Arc's `SearchClientManager.ProfileSpecificState`: what the bar reads of the profile's Chromium services.
- **`CommandBarRanking.ProfileState.siteEngagementScores`**: By host, as Arc keys them. Ody's own: the highest score of a host's origins, as Arc's rule for them isn't known.
- **`CommandBarRanking.Tab.url`**: As Arc's `urlForTab`: the live page's, else the saved one.
- **`CommandBarRanking.Tab.spaceName`**: The owning Space's, for a tab of another Space; Arc offers those only before anything is typed.
- **`CommandBarRanking.Tab.activeAt`**: When the bar's window last showed it, else when it was made there; nil for a tab the window never had.
- **`CommandBarRanking.Tab.saveLevel`**: Pinned tabs and Favorites: folders above them; nil for the rest, as ASE2 gives unsaved items its default.
- **`CommandBarRanking.Tab.isSplitView`**: A split's row, as the focused pane's tab.
- **`CommandBarRanking.CommandUsage`**: As Arc's `TypeTravelUsage`: the last 15 execution dates and total frequency per profile.
- **`CommandBarRanking.maxSuggestions`**: The `maxSuggestions` Arc's bar gives ASE2. Where Arc cuts the list wasn't traced, so the cut after ranking is Ody's own.
- **`CommandBarRanking.maxEmptySuggestions`**: Arc's `maxNullStateNavigationSuggestions`.
- **`CommandBarRanking.Boost`**: ASE2's boosts that Ody's rows can get, with its `BoostConfiguration` score and weight.
- **`CommandBarRanking.rank`**, at `for tab in tabs where tab.spaceName == nil {`: As Arc's sidebar provider: the Space's own tabs and Favorites whose title or whole URL holds the query.
- **`CommandBarRanking.candidates`**, at `candidate.values[.lastNavigated] = tab.tab.viewedAt.map { now.timeIntervalSince($0) }`: As Arc's `SidebarTab.timeLastActiveAt`.
- **`CommandBarRanking.rank`**, at `for command in commands where command.matches(lowercaseQuery: lowered, queryTokens: …`: As Arc's TypeTravel provider: matched enabled commands with their bump and per-profile usage.
- **`CommandBarRanking.additional`**: As Arc's Chromium provider: of the additional results only pages and what was typed, without a rank.
- **`CommandBarRanking.visitedRanks`**: As ASE2 reads the profile's most visited sites and engagement scores. Ody's own, as Arc's wasn't decoded: only a tab or a page is given them, a site is found by its readable URL, and its rank counts from 0.
- **`CommandBarRanking.empty`**: As Arc's null state, which ASE2 never scores, in its builder's order: ⌘L's current page; the tabs the window has shown or made, latest first; the open tabs of the most visited sites, in the sites' order; the other tabs by their own last view; then the most visited sites that aren't rows yet, without the Web Store. One row for an address and four in all. Arc fills up to five with its onboarding links, which Ody leaves out; a tab never viewed has a creation date in Arc, and comes last here as Ody's own.
- **`CommandBarRanking.add`**: As seen in Arc: from ⌘L a tab is a page to load, "Title — address" with no Switch to Tab.
- **`CommandBarRanking.boosts`**: ASE2's `Boost.applies`, for a tab and for Chromium's rows: the URL boosts go to a tab and to a page (history, a typed URL, a navigation suggestion), the search-only one to a search. Of the three URL boosts a page gets at most one; a tab can get both `exactURL` and `baseDomain`. Two of its conditions are narrowed to Arc's live orders, which the decoded ones don't reproduce: the typed search gets no `autocompleteSearchOnly`, as a matching page always stood above it, and a navigation suggestion gets no `baseDomain`, as "quillbot.com" stood below the history rows for "quill".
- **`CommandBarRanking.completes`**: Arc compares a typed URL's own text, and any other page's readable URL.
- **`CommandBarRanking.applyPostSortRules`**, at `if let lastPick, now.timeIntervalSince(lastPick.selectedAt) <= 86_400,`: ASE2's target index for the pick wasn't decoded; the top is Ody's reading of "promote".
- **`CommandBarRanking.applyPostSortRules`**, at `applyPreferredMaxRanks(&rows, query: query)`: ASE2's next pass moves the current page off the top when `derankCurrentItemURLEnabled` is set. In Arc's live runs the current page stayed first, so the flag reads as off and the pass is left out.
- **`CommandBarRanking.applyPostSortRules`**, at `if query.contains(" "), rows.first?.row.isCommand != true,`: ASE2 asks that the query isn't a URL, which is read here as Chromium offering no typed URL, and keeps a top Type Travel command in place (Arc 1.174.3 `0x101d74074`, `cmp w0, #7`).
- **`CommandBarRanking.mergeTabsWithHistory`**: ASE2's two passes after the sort: a history row gives its place to the open tab of its page, and the tab or history row that comes later goes. So a tab and its page are one row, the tab, at the better of their places.
- **`CommandBarRanking.applyPreferredMaxRanks`**: ASE2's preferred max ranks as Arc's bar sets them for a window that isn't incognito: the typed search no lower than second, or first for a search operator, and a typed URL of four characters or more first. From the bottom up, a row below its rank moves up to it, once.
- **`CommandBarRanking.isSearchOperator`**: Arc's pattern for a search operator such as "site:example": two words around a colon, the first not a URL scheme.
- **`CommandBarRanking.firstMatch`**: Ody's own, as Arc's matcher wasn't decoded: 2 for a prefix, 1 at a word start, 0.5 inside a word.
- **`CommandBarRanking.readable`**: As Arc's human-readable URL, which its boosts and dedup compare lowercased.
- **`CommandBarPicks`**: As Arc's `queriesToSelectedArchetype` and `typeTravelUsage` in `StorableCommandBarAdditionalRanking.json`: by profile, the row picked for a query (promoted for 24 hours) and command execution counts. Older picks no longer count, so they are dropped, and so are a profile's entries when it is gone, both as Ody's own: Arc keeps them.
- **`CommandBarProfileStates`**: As Arc's `SearchClientManager.ProfileSpecificState`, by browser context. Ody's own, as Arc's schedule wasn't traced: Chromium is asked when a bar opens or takes another profile, never as it is typed in, and a bar shows the last answer until the next arrives.
- **`CommandBarProfileStates.states`**: The engine keeps a context for good; holding it keeps its identity from being reused.
- **`CommandBarProfileStates.refresh`**: `update` gets the sites and scores, then the same with the favicons the profile keeps for new sites.

Related: [Sidebar state](../sidebar/README.md) · [Peek](../peek/README.md).

Return to the [feature inventory](../README.md).
