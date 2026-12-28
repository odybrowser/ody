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
address and ordered files. [PersianBlocker](#persianblocker) is the one
exception: its files are Ody's choice. `BlockListCatalogue.swift` holds the
first three categories and `BlockListCatalogue+Regional.swift` the regional
ones.

Arc and Dia download the lists from a mirror on Dia's servers. Ody takes each
file from the address the mirror's path names, which is its authors' own:
`easylist.to`, `raw.githubusercontent.com`, `ublockorigin.github.io` and the
regional projects' hosts. The app ships no list text apart from
PersianBlocker's one restated exception, and nothing is downloaded while the
blocker is off or for a list that is not selected.

The catalogue has 92 files. The manifest's 91 answered on 2026-12-27, one of
them PersianBlocker's wrapper, which the catalogue leaves out. PersianBlocker's
two answered on 2026-12-28. Two things to know about them:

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
A list's files are joined with LF in the catalogue's order.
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

### PersianBlocker

The manifest names one file for this list, `PersianBlocker.txt`. It holds no
rules, only `!#include` lines that name the list's parts, and the engine does
not follow includes. With that file alone the list blocked nothing in Ody,
which a live run on 2026-12-27 confirmed.

Ody keeps the list's identifier, name and place in the dialog, and downloads
two of the parts from the same repository in the wrapper's place:
`PersianBlockerAds.txt` and `PersianBlockerTrackers.txt`. A saved selection
of the list carries over. A cache that still holds the wrapper is replaced
at the next update, because the two addresses are new to it.

The list is partial in Ody, in two ways.

**Parts left out.** The wrapper also includes these, and Ody downloads none
of them:

- **The old list**, which its authors are retiring. It has 57 `!#if` blocks.
  The engine reads those lines as comments, so rules meant for other blockers
  and platforms would apply as well.
- **Video censorship, half-price sites, malware and phishing.** They are not
  ad or tracker lists.
- **The mobile part**, which the wrapper includes for mobile blockers only.

**Rules the engine skips.** Chromium's parser drops a rule with an option it
does not know. Counted against the parser's rules on the files of 2026-12-28,
not measured in the engine:

| File | Blocking rules read | Exceptions read | Hiding rules indexed |
| --- | --- | --- | --- |
| `PersianBlockerAds.txt` | 65 of 76 | 11 of 12 | 99 of 112, and 4 of 4 exceptions |
| `PersianBlockerTrackers.txt` | 38 of 44 | none in the file | none in the file |

- **Dropped blocking rules** use `from=`, `redirect=`, `method=`,
  `important` or `removeparam=`. A dropped blocking rule blocks less and
  breaks nothing.
- **Scriptlets** are skipped, 5 in the ads file and 12 in the trackers file.
- **Hiding rules** are dropped when they exclude a domain with `~` or have a
  pseudo-class and no class or id to index. Five indexed rules use uBlock's
  `:style()`, which is not CSS, so they do nothing.

**One exception is restated.** The ads file blocks `onclick.ir` and allows one
address on one site:

```
@@||api.onclick.ir/ifilo/vast.xml^$xhr,domain=ifilo.net
```

The parser has no `xhr` option and drops this rule too, which would leave the
request blocked where upstream allows it. While the downloaded text holds
exactly that line, Ody hands the engine this rule after the list's text:

```
@@||api.onclick.ir/ifilo/vast.xml^$other,domain=ifilo.net
```

- **Why `other`.** It is the type the engine gives a fetch or XHR request,
  as [Page loading](#page-loading) says. Chromium's `xmlhttprequest` type
  would parse and never match.
- **What else it allows.** `other` is wider than XHR: it also covers fetch,
  a beacon and the other requests the engine has no narrower type for. The
  address, the path and the site stay as narrow as upstream's.
- **When it stops.** If upstream changes or removes the line, Ody adds
  nothing. Leading and trailing spaces are ignored in the comparison.
- **Where it lives.** `BlockListFeed.restated` holds the pair and
  `BlockListFeed.text(joining:)` adds the rule. `BlockList.json` keeps
  upstream's text as downloaded.

It is the only exception in the two files that the parser drops. No other
list has restated rules, and the engine's handling of rules is unchanged.

Arc's and Dia's manifest names the wrapper, and the mirror they download
from served it unchanged on 2026-12-27. From their code and the engine they
share, selecting the list there is expected to block nothing. Neither was
run with the list selected, so that is an inference.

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

## Reload nudge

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

Nothing follows that reload. Dia then asks "Did that fix the issue?" with a
thumbs-down and a thumbs-up button, and neither answer changes anything: in
Dia 1.61.0 the thumbs-down, the thumbs-up and the close button each closed the
popover with the host still excluded and no reload. Dia records the answer for
its makers. Ody records nothing, so the author dropped the follow-up on
2026-12-27.

## Page loading

Core compiles the selected text on a background thread using Chromium's
filter-list parser and ruleset indexer. An immutable shared-memory snapshot
contains the network and cosmetic rules. Browser and renderer throttles match
requests locally; there is no Swift call for each request. Rule updates are
sent to existing renderer processes and replayed to new ones.

The browser throttle exempts main documents and first-party requests. The
renderer throttle also checks first-party subresources, as Arc's does.
Request destinations select the filter resource type; fetch/XHR use OTHER,
as in Arc's engine, so a rule typed `xmlhttprequest` alone never matches.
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
- The catalogue's lists, names, categories, info addresses and file order,
  except PersianBlocker's files.
- The three toggles' category rules and the header button's two titles.
- The cookie sentence, the advanced dialog's texts, sections and sizes.
- Launch without waiting for rules, and the update rules.

**Dia's, from its code and from Dia 1.61.0 on screen on 2026-12-27:**

- The automatic reload after a site change, of that page only.
- The prompt's title, two messages and buttons, and Cancel undoing the change.
- The nudge's trigger, its hosts, its once-per-host rule and its texts. The
  count of three is the one Dia serves.
- The nudge's size: 242 wide inside 16 above and 12 on the other sides, 13 pt
  text on an 18 pt line, a 26-high button. With a one-line title it is 149
  high with its margins.
- The close button's accessibility name, Close.
- The nudge in a split. Dia gives each pane its own navigation bar and hangs
  the nudge from the reloaded pane's Site menu button. Ody hangs it from the
  focused pane's button, which is the pane a reload acts on.

**The advanced dialog and the General section are Arc's design.** Dia
1.61.0's dialog agrees on checkbox rows and on the order of the 42 lists. The
author took two details from Dia's screen on 2026-12-27:

- **The gap under the title**, 14 points. Arc's code puts the text right
  under it.
- **The info buttons in a column at the right**, their edge 44 points from
  the dialog's. Arc's code puts each right after its list's name.

Where Dia's screen differs otherwise, Ody keeps Arc's:

| | Arc's, as Ody has it | Dia 1.61.0 |
| --- | --- | --- |
| Size | 422 wide, rows in a 342-high scroll area | 400 × 350, rows in a 186-high table |
| Text | No link | Ends with **Learn more**, to Dia's security page |
| Section titles | Scroll with the rows | Stay pinned while the rows scroll |
| Fourth section | Regional Ad Blockers | Regional |
| Last section | None | BCNY, with BCNY Blocklists |

**Ody's own, where Arc's or Dia's choice is unknown or does not fit:**

- **Upstream addresses.** Arc and Dia use Dia's mirror. Ody must not depend
  on it.
- **PersianBlocker's two files and its restated exception.** Arc and Dia name
  the wrapper file, which holds no rules. See
  [PersianBlocker](#persianblocker).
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
- **The nudge is skipped while a Peek is open.**
- **The nudge's button text weight.**
- **No follow-up after Turn Off Ad Blocker**, by the author's decision. Dia
  shows one whose answers change nothing.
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
- **PersianBlocker is partial**: two of its parts, and of those the rules
  the parser reads. See [PersianBlocker](#persianblocker).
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
  second. Turn Off Ad Blocker excludes the host and reloads, no popover
  follows, and three more reloads there show nothing.
- Checked while the count was two: nothing after eleven seconds, a new count
  on another host, no return after the close button, and Cancel in the prompt
  restoring the setting.
- The dialog's text starts 14 points under its title, and every info button
  sits in one column whose edge is 45 points from the dialog's.
- In a split, the nudge hangs from the focused pane's button, one popover at
  a time, in either pane, with the page toolbar off and on, in a pane 230
  points wide and in a Developer Mode pane. A single page still shows the
  nudge from the sidebar's field.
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
- The nudge and Turn Off Ad Blocker work on a real page. Two reloads show
  nothing and the third shows the nudge. Two reloads, eleven seconds and a
  third show nothing. Turn Off Ad Blocker excludes the host with one reload
  and no popover follows.
- After a clean quit and relaunch, the restored page has its elements hidden
  and its later requests blocked.
- A click outside the nudge closes it, and it returns when three reloads fall
  inside ten seconds again. Reloads from before the click still count. Its
  close button closes it and three more reloads do not bring it back.
- On the same host as in Dia 1.61.0, the nudge has Dia's size and its text
  rows sit within half a point of Dia's.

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

**Live engine, PersianBlocker**

These ran on 2026-12-28 on a renamed live copy with its own data directory
and the mock keychain, through the Chrome DevTools MCP command line. The
engine was an existing Chromium 159.0.8154.113 build whose ad-block sources
equal this branch's; nothing was compiled for it. Every host resolved to a
local test site whose log shows which requests left the engine. Ody
downloaded the list's files itself from their real address, with the list as
the only one selected.

- **Fresh profile.** Ody saved the two files, byte for byte the upstream
  ones. In a regular tab, images from `adverge.ir`, `cdn.yektanet.com` and
  `metrix.ir` were blocked and a control host loaded. The `.zxc` element was
  hidden on every site and `.top-large-ads` on `par30games.net` only.
- **The restated exception**, by XHR from a page:

| Request | From `ifilo.net`, `www.ifilo.net` | From another site |
| --- | --- | --- |
| `api.onclick.ir/ifilo/vast.xml`, also by fetch and beacon | loaded | blocked |
| `api.onclick.ir/ifilo/vast.xml/more` | loaded | blocked |
| `api.onclick.ir/ifilo/vast.xmlx`, `/ifilo/other.xml`, `/other/path` | blocked | blocked |
| The same path on `onclick.ir`, `cdn.onclick.ir`, `api.on-click.ir` | blocked | blocked |
| `api.onclick.ir/ifilo/vast.xml` as an image, a script or a frame | blocked | blocked |

- **Without the upstream line.** With that line taken out of the saved text,
  Ody added nothing and the request was blocked on `ifilo.net` too.
- **Quit and relaunch.** `BlockList.json` was untouched and the same probes
  were blocked and hidden.
- **A cache from before this change**, holding the wrapper alone: after
  launch it held the two files and the probes were blocked and hidden.
- **Updates.** A four-hour-old cache whose files are unchanged upstream kept
  its text and dates. With other ETags it took upstream's text, and a rule
  planted in the old text stopped blocking.
- **Off.** With the list not selected, and with the blocker off, every probe
  loaded and both elements showed.
- **A web frame inside an extension's page.** The same frame had its image
  blocked and its element hidden under an ordinary page, and both shown under
  the extension's page.
- **Stub engine.** The renamed stub copy started with the list selected and
  saved the same two files.

Download failures cannot be made on a running copy without touching the
Mac's network, so these ran in a headless build of the feature's own source
files with the downloads answered locally:

- **One file fails.** With a wrapper-only cache, with no cache and with a
  two-file cache, the saved file stayed as it was and the earlier text stayed
  in use. General's message read "Couldn’t download filters." with nothing
  saved and "Couldn’t update filters. Saved rules are still in use."
  otherwise.
- **A wrapper-only cache whose update fails** keeps blocking nothing until
  the next hourly try, and the second message is what General shows then.
- **Conditional requests** sent each file's saved ETag. A 304 for one file
  and new text for the other saved the pair with the old file's date kept.
- **Upstream drops its exception.** The restated rule was no longer added.
- **Ticking and clearing the list** in a running blocker downloaded and
  applied it, then applied no lists.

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
- Cancel and Reload in the prompt after Turn Off Ad Blocker, on a page with
  unsaved text, were not run again once the follow-up was removed. The nudge
  needs the native reload command and its own button, which the Chrome
  DevTools MCP cannot press. Answering the prompt from DevTools does not
  stand in for Cancel either: from the code, the engine then closes the
  dialog itself, and that path drops the prompt without its undo. Also from
  the code, Turn Off Ad Blocker goes through the same `SiteBlockingSwitch`
  as the site row, whose Cancel was run on both engines.
- PersianBlocker in Arc or Dia, and its rules on the sites they are written
  for. The probes above are local pages under those sites' names.
- Whether a restored page loaded before its rules arrived. The cookie check
  shows an open page takes new rules without a reload.
- Lists beyond the eight probed: the other regional lists were fetched and
  counted, not loaded into the engine.
