# Ad blocker

Ody's built-in blocker is opt-in in **Settings → General**, as Arc's is. It
stays off until **Turn On** is pressed. The switches and site exclusions apply
to every profile, following Arc's native blocker.

- **Block Ads**, **Block Trackers** and **Block Cookie Banners** each act on a
  category of filter lists.
- **Ad Block Settings…** opens a dialog with one row per list.
- Site Controls has **Block Ads & Trackers** for the current host. Changing it
  reloads the page, as Dia does. The engine stops blocking on the whole site
  that host belongs to, as Arc's and Dia's does.
- Three reloads of a page within ten seconds offer to turn the blocker off for
  that site, as Dia does.

## Lists and updates

The catalogue is Arc's list manifest of 2026-12-11 without its `bcny` entry:
42 lists in four categories.

| Category | Lists |
| --- | --- |
| Ad blockers | EasyList, uBlock - Ads, uBlock - Unbreak |
| Trackers | EasyPrivacy, uBlock - Privacy |
| Cookie banners | EasyList - Cookie Notices, uBlock – Cookie Notices |
| Regional ad blockers | 35 lists, one for a language or a country |

Each entry keeps the manifest's identifier, display name, category, info
address and ordered files. `BlockListCatalogue.swift` holds the first three
categories and `BlockListCatalogue+Regional.swift` the regional ones.

Arc and Dia download the lists from a mirror on Dia's servers. Ody takes each
file from the address the mirror's path names, which is its authors' own:
`easylist.to`, `raw.githubusercontent.com`, `ublockorigin.github.io` and the
regional projects' hosts. The app ships no list text, and nothing is
downloaded while the blocker is off or for a list that is not selected.

All 91 files answered on 2026-12-27. Three things to know about them:

- **PersianBlocker** has no effect. Its file holds no rules, only
  `!#include` lines that name other files. The mirror Arc and Dia download
  from serves the same file, and the engine in Arc, Dia and Ody does not
  follow includes. So selecting it blocks nothing in any of the three. It
  stays in the catalogue because Arc and Dia list it.
- **Two addresses redirect**, and the download follows them: `adblock.ee`
  to `ubo-et.lepik.io`, and Liste AR to a lower-case file name.
- **Dia's `bcny` lists are left out.** They are overrides written for Dia and
  exist only on its servers.

One `AdBlocker` serves every window and profile. It owns the saved selection,
the exclusions and the update loop in `Features/AdBlocker/`, and reaches the
engine through `BlockListEngine`, which `macOS/EngineBlockLists.swift` answers
with ODK. ODK only carries the selected lists' text and the excluded hosts to
the engine, which answers whether the rules were applied.

`BlockList.json` stores each file's text, address, ETag and last-update date.
A list's files are joined with LF in the manifest's order.
`AdBlockSettings.json` stores the master switch, the selected list identifiers
and the excluded hosts. Both are in Ody's data directory.

Launch does not wait for the rules, as Arc's does not. `AdBlocker.start`
returns at once and the window opens. The cached text is read and compiled in
the background, and pages that are already open receive the rules when they
are ready. Until then a page loads unfiltered.

While enabled, updates run at startup and hourly, with a three-hour minimum
age per address. Conditional requests send the saved ETag. A 304 retains the
old text and timestamp. A failed file retains the list's previous text.
Successful downloads are written atomically. General shows a download in
progress and any failure. These collection rules follow the Arc research.

## Settings

`AdBlockPreferences` draws the General section. The header button reads
**Turn On** while the blocker is off and **Turn Off All** while it is on,
which are Arc's two titles. While it is off the rows below are dimmed and
disabled, as Arc's are.

Each toggle follows Arc's rule for its category:

| Toggle | Turning it on selects | Turning it off clears | Reads on when |
| --- | --- | --- | --- |
| Block Ads | the ad blockers | the ad blockers and every regional list | any of those is selected |
| Block Trackers | the trackers | the trackers | any tracker list is selected |
| Block Cookie Banners | the cookie lists | the cookie lists | any cookie list is selected |

A toggle also reads off while the master switch is off. Turn On only flips the
master switch and keeps the selection. `BlockListToggle` holds the categories
and `AdBlocker.isOn` and `AdBlocker.set` apply the rule.

Arc's Block Ads also selects the regional lists whose languages match the
Mac's preferred languages. The lists carry no language in the manifest, so in
practice it selects none, and Ody has no language matching.

The cookie row has an info symbol beside its title. Its tooltip is Arc's
sentence: "Blocking cookie banners may cause pages to load incorrectly."

`AdBlockSettingsDialog` is Arc's Advanced Ad Block Settings. Its sizes come
from Arc 1.172.1's code: 422 wide with 24 of padding, an 18 pt title, 14 pt
body text, a scrolling area 342 high, sections 16 apart with 14 pt semibold
titles, and rows 8 apart with 13 pt labels and an info button that opens the
list's page in a tab. Each row changes one list and leaves the others alone.

## Site toggle and reload

The **Block Ads & Trackers** row in Site Controls excludes the page's host or
includes it again. `SiteBlockingSwitch` then follows Dia's order:

1. It saves the exclusion and sends it to the engine.
2. It reloads that page through `PageRequestCenter.reload`, with a prompt to
   use if the page asks before unloading. No other tab reloads.
3. If the page has unsaved changes, its `beforeunload` dialog arrives. The
   dialog shows Dia's words in place of the engine's.
4. **Reload** goes on with the reload. **Cancel** puts the setting back and
   leaves the page as it was.

| Change | Prompt |
| --- | --- |
| Blocking turned off | Reload webpage? To update ad blocking settings, Ody needs to reload this page. If you continue, changes you made may not be saved. |
| Blocking turned on | Reload webpage? To remove ads and trackers, Ody needs to reload this page. If you continue, changes you made may not be saved. |

A page without unsaved changes reloads with no prompt. The prompt waits only
for that reload: it is dropped when the page stops loading, so a later reload
of the same page shows the engine's ordinary question.

### The row and the engine read an exclusion differently

The app stores the page's host as it is and the row reads Off only on that
exact host. The engine stops blocking on every host of the same site. After
the row is turned off on `www.example.com`:

| Page | Blocking | Row reads |
| --- | --- | --- |
| `www.example.com` | off | Off |
| `shop.example.com`, `example.com` | off | On |
| `www.example.org` | on | On |

Arc and Dia have the same mismatch: their apps keep a set of host strings and
their engine compares sites. Ody mirrors it and does not correct the row.
Turning the row off and on again on `shop.example.com` adds and removes that
host only, so the site stays unblocked until `www.example.com` is turned back
on.

## Reload nudge and follow-up

`ReloadNudge` holds Dia's rule, one per window.

- **What counts:** the reload button, **Refresh the Page** and **Force
  Refresh the Page**, by menu or shortcut.
- **Where:** a web page whose host is not excluded, while the blocker is on.
  `localhost`, its subdomains and IP addresses never count.
- **When it shows:** on the third counted reload of the same host within
  ten seconds. A reload on another host starts the count again. Three is the
  number Dia serves to its users: Dia 1.61.0 showed nothing after two reloads
  and the nudge after the third. The default in Dia's code is two, which a
  remote flag overrides. Ody has no remote flags and takes the served number.
- **Once per host:** after **Turn Off Ad Blocker** or the close button, it
  does not return until a reload on another host has been counted. A click
  outside closes it without that effect.

The popover hangs from the Site Controls button and reads "“site” not working
correctly? Some sites need ads and trackers to load properly." In a split it
hangs from the focused pane's button, or from that pane's Site Settings button
in Developer Mode, and the sidebar's field takes no part. A pane too narrow
to show its button still shows the popover, where the button would be. **Turn
Off Ad Blocker** excludes the host and reloads through the same switch as the site
toggle, so a page with unsaved changes asks first and Cancel puts the setting
back.

When that reload ends on the same address, the same button shows "Did that
fix the issue?" with a thumbs-down and a thumbs-up button. As in Dia, neither
answer changes the setting: the host stays excluded and the popover closes.
In Dia 1.61.0 the thumbs-down, the thumbs-up and the close button each closed
the popover with the host still excluded and no reload. Dia records the answer
for its makers, and Ody records nothing.

## Page loading

Core compiles the selected text on a background thread using Chromium's
filter-list parser and ruleset indexer. An immutable shared-memory snapshot
contains the network and cosmetic rules. Browser and renderer throttles match
requests locally; there is no Swift call for each request. Rule updates are
sent to existing renderer processes and replayed to new ones.

The browser throttle exempts main documents and first-party requests. The
renderer throttle also checks first-party subresources, as Arc's does.
Request destinations select the filter resource type; fetch/XHR use OTHER.
Requests blocked by Ody return Chromium's `ERR_BLOCKED_BY_CLIENT`. Redirects
are not rechecked by these throttles.

At document start, each frame receives a stylesheet built from matching domain
and generic selectors, with cosmetic exceptions applied. CSS also hides
matching elements added later. Changing rules, exclusions or the master
switch replaces or removes the stylesheet in open documents.

Site exclusions are decided from the request alone, as Arc's are: its
initiator, its top frame's origin, and for the browser's own requests the top
frame in their isolation info. Blink already knows the top frame for frames
and dedicated workers; a Chromium patch copies it onto the network request,
where Arc added the same field. It is not sent over Mojo.

A synchronous load, such as a synchronous XHR sent as a page hides, moves
every throttle of its request to another thread. Chromium's default for that
move is a fatal error, so `AdBlockThrottle` overrides
`DetachFromCurrentSequence` with nothing: the rules and exclusions it reads
are thread-safe, and the throttle can go as it is.

Each of those origins is compared with the excluded hosts by site, as ArcCore
compares them. `AdBlockState::SetExcludedHosts` turns every host into the
origin of `https://` plus the host. `AdBlockSnapshot::IsExcluded` then answers
yes when Chromium's `SameDomainOrHost` does for any of them, with private
registries counted:

- **Same site.** `www.example.com`, `shop.example.com` and `example.com`
  share the registrable domain `example.com`, so excluding one excludes all.
- **Private registries stay apart.** `alpha.github.io` and `beta.github.io`
  are different sites, because `github.io` is a registry on the public
  suffix list.
- **Hosts without a registrable domain** match only themselves: an IP address
  or `localhost`.
- **Extension origins are always excluded.** A `chrome-extension` origin
  counts as excluded whatever the list holds, so a web frame inside an
  extension's page is not filtered. Requests an extension starts itself were
  already left alone, since only requests from web origins are matched.

The cosmetic stylesheet uses the same check on the frame's address and on the
top frame's origin.

Two small Chromium patches support this. One installs Ody's renderer client in
macOS helpers; those helpers enter `ChromeMainDelegate` rather than Ody's
browser delegate. The client preserves Chrome's renderer hooks and throttle
provider. The other adds the top frame's origin to renderer requests.

## Whose behaviour each part is

**Arc's, from its code and manifest:**

- Settings in General, global rules and exclusions, off until turned on.
- Exclusions matched by site in the engine and by exact host in the app.
- The catalogue's lists, names, categories, info addresses and file order.
- The three toggles' category rules and the header button's two titles.
- The cookie sentence, the advanced dialog's texts, sections and sizes.
- Launch without waiting for rules, and the update rules.

**Dia's, from its code and from Dia 1.61.0 on screen on 2026-12-27:**

- The automatic reload after a site change, of that page only.
- The prompt's title, two messages and buttons, and Cancel undoing the change.
- The nudge's trigger, its hosts, its once-per-host rule and its texts. The
  count of three is the one Dia serves.
- The follow-up's texts, its button order and its answers changing nothing.
- The popovers' sizes: 242 wide inside 16 above and 12 on the other sides,
  13 pt text on an 18 pt line, 26-high buttons. A nudge with a one-line title
  is 149 high with its margins and the follow-up 173.
- The follow-up's two answers are filled 32 high in their 26-high row, three
  points above and below it.
- The accessibility names Close, dislike and like.
- The nudge in a split. Dia gives each pane its own navigation bar and hangs
  the nudge from the reloaded pane's Site menu button. Ody hangs it from the
  focused pane's button, which is the pane a reload acts on.

**Where Dia's screen differs from Arc's code, Ody keeps Arc's.** The advanced
dialog and the General section are Arc's design. Dia 1.61.0's dialog agrees on
checkbox rows and on the order of the 42 lists, and differs in these points:

| | Arc's, as Ody has it | Dia 1.61.0 |
| --- | --- | --- |
| Size | 422 wide, rows in a 342-high scroll area | 400 × 350, rows in a 186-high table |
| Under the title | The text follows at once | A gap of about 14 points |
| Text | No link | Ends with **Learn more**, to Dia's security page |
| Section titles | Scroll with the rows | Stay pinned while the rows scroll |
| Info button | Right after the list's name | In a column at the right edge |
| Fourth section | Regional Ad Blockers | Regional |
| Last section | None | BCNY, with BCNY Blocklists |

**Ody's own, where Arc's or Dia's choice is unknown or does not fit:**

- **Upstream addresses.** Arc and Dia use Dia's mirror. Ody must not depend
  on it.
- **First selection.** A profile with no saved file starts with the ad
  blockers and trackers selected, which is what Arc selects when its blocker
  is first set up. A saved selection is kept as it is.
- **Row controls in the dialog.** Arc's code sets no toggle style there, which
  on macOS draws a checkbox. Ody uses checkboxes. Arc's dialog was not seen
  live. Dia's was, and it draws checkboxes.
- **Title weight in the dialog.** The 18 pt size is Arc's. The weight was not
  recovered and Ody uses semibold.
- **No Learn More link.** Arc's dialog text ends with a link to a help page
  that no longer exists.
- **The cookie sentence as a tooltip.** Arc passes it to a helper beside the
  info symbol. That helper is likely a tooltip, and Ody shows one.
- **Site Controls closes on the toggle**, so a prompt is not hidden behind it.
  What Dia's menu does then is unknown.
- **The nudge is skipped while a Peek is open**, and its follow-up is dropped
  if the page is no longer in front when the reload ends. Dia likely retries
  when the tab is selected again.
- **The popovers' button text weight.**
- **Follow-up address match.** Dia compares the two addresses in lower case,
  with `http` read as `https` and `www.` dropped. How it treats the query and
  fragment is unknown. Ody compares the whole address that way.
- **Chromium's standard blocked-request error.** Arc has its own code.

## Limits

- **The row can read On where nothing is blocked.** The engine excludes a
  whole site and the app checks the exact host, as Arc and Dia do. See
  [the table above](#the-row-and-the-engine-read-an-exclusion-differently).
- **No scope dialog.** Dia asks whether to turn the blocker off everywhere or
  for this site when its Privacy switch is turned off. Ody's switch is the
  master switch and the Site Controls row is the per-site choice.
- **Left out on purpose:** Arc's own blocked-request error code, its
  extension-conflict management, the blocked-request count, settings sync and
  the onboarding step.
- **Not implemented:** custom subscriptions, scriptlets and `!#include`.
  Chromium's parser determines supported filter syntax; `+js` rules are
  omitted.
- `$document` and `$genericblock` exceptions are matched against the request's
  address rather than the page that loads it, as Arc does, so an allowlisted
  page's own third-party loads are still filtered.
- A service worker has no top frame, so only its own origin is checked against
  the exclusions.

This is not a claim of complete Arc, Dia or uBlock Origin parity.

## Verification

The Swift products build. Checks ran on renamed copies of the bundle with
their own data directories, one on the stub engine and one on the live engine
with the mock keychain. The live copy used the Chrome DevTools MCP command
line and a local test site with one request and one element per list.

**Stub engine**

- General reads Turn On with the rows dimmed, then Turn Off All with Block Ads
  and Block Trackers on and Block Cookie Banners off.
- Each toggle changes exactly its categories in `AdBlockSettings.json`.
- The dialog shows the four sections in order. A regional row changes one
  list, the info button opens the list's page and Done closes it.
- The site row reloads the page. With the stub's leave question on, the prompt
  reads Dia's words for both directions, Cancel restores the setting and
  Reload keeps it. An ordinary reload afterwards asks the engine's question.
- The nudge shows on the third reload within ten seconds and not on the
  second. Turn Off Ad Blocker excludes the host, reloads and shows the
  follow-up, whose answers read dislike and like to accessibility.
- Checked while the count was two: nothing after eleven seconds, a new count
  on another host, no return after the close button, and Cancel in the prompt
  restoring the setting with no follow-up.
- In a split, the nudge hangs from the focused pane's button, one popover at
  a time, in either pane, with the page toolbar off and on, in a pane 230
  points wide and in a Developer Mode pane. The follow-up was checked in one
  pane. A single page still shows the nudge from the sidebar's field.
- Resting the pointer on the cookie row's info symbol shows the tooltip with
  Arc's sentence.

**Live engine**

- With the five default lists, each list's request is blocked and each
  list's element hidden, while the cookie, regional and control ones load.
- Block Cookie Banners blocks the cookie request and hides both cookie
  elements in the open page, before any reload.
- EasyList Germany from the dialog blocks and hides its probes, and stops when
  it is cleared. Block Trackers and Block Ads off release their own lists.
- The site row reloads the page by itself in both directions.
- A page changed by a click asks with Dia's words. Cancel leaves the page and
  the setting as they were. Reload reloads it unfiltered.
- The nudge, Turn Off Ad Blocker and the follow-up work on a real page. Two
  reloads show nothing and the third shows the nudge. Two reloads, eleven
  seconds and a third show nothing.
- After a clean quit and relaunch, the restored page has its elements hidden
  and its later requests blocked.
- A click outside the nudge closes it, and it returns when three reloads fall
  inside ten seconds again. Reloads from before the click still count. Its
  close button closes it and three more reloads do not bring it back.
- On the same host as in Dia 1.61.0, both popovers have Dia's sizes and their
  text rows sit within half a point of Dia's.

**Live engine, site matching**

These ran on a copy whose engine was linked from this branch's Core with the
objects of an existing Chromium build. Core was not rebuilt in full. The test
site answered for every host, with one rule for a third-party ad host and one
cosmetic rule. Each page loaded an image from the ad host, held one element
for the cosmetic rule, and could add a dedicated worker that fetched from the
ad host, a frame from another site, and a frame served by the ad host. That
last frame is a navigation, which only the browser's throttle sees. A blocked
request never reached the test server.

| Excluded | Page | Result |
| --- | --- | --- |
| nothing | every page | image, worker and ad frame blocked, element hidden |
| `www.example.com` | `www.example.com`, `shop.example.com`, `example.com` | all loaded and shown, in the page and in its frame from another site |
| `www.example.com` | `www.example.org` | blocked and hidden |
| `www.example.com` | `www.example.org` with a frame from `shop.example.com` | the page blocked and hidden, the frame loaded and shown |
| `shop.example.com` | `www.example.com`, `example.com` | loaded and shown |
| `alpha.github.io` | `alpha.github.io` | loaded and shown |
| `alpha.github.io` | `beta.github.io`, `github.io` | blocked and hidden |

- The row was turned off and on through Site Controls, and open pages
  followed after their reload.
- With `www.example.com` excluded, the row on `shop.example.com` and on
  `beta.github.io` read On.
- After a quit and relaunch with `www.example.com` saved, `shop.example.com`
  loaded unfiltered and `www.example.org` was filtered.

**Measured** on the live copy, five launches each, medians:

| | Rule compile | First window | Browser process | All processes |
| --- | --- | --- | --- | --- |
| Launch waits, EasyList and EasyPrivacy (before) | 0.11 s | 0.63 s | 102 MB | 312 MB |
| Launch does not wait, the same two lists | 0.12 s | 0.50 s | 108 MB | 319 MB |
| Launch waits, the five default lists | 0.16 s | 0.70 s | 108 MB | 321 MB |
| Launch does not wait, the five default lists | 0.17 s | 0.50 s | 114 MB | 327 MB |

The two lists are 3.8 MB of text and the five are 6.8 MB. Memory was read
twelve seconds after launch with one window.

**Not checked**

- The dialog was not compared with Arc on screen. Its sizes come from Arc's
  code.
- The prompt before a reload was not compared with Dia's on screen. Its words
  match. Dia shows a sheet with its icon, and Ody shows its own dialog.
- Dia's nudge with a site name too long for one line.
- A web frame inside an extension's page, which the engine now leaves
  unfiltered.
- Whether a restored page loaded before its rules arrived. The cookie check
  shows an open page takes new rules without a reload.
- Lists beyond the eight probed: the other regional lists were fetched and
  counted, not loaded into the engine.
