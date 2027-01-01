# Page lifecycle and background optimizer

**Proactive optimization is the Memory Saver setting, on by default.**
[EngineOptimizer][optimizer] runs its timer only while
[the switch](#memory-saver) in Settings is on, and it is on until the user
turns it off. Lifecycle reporting and
recovery from an engine discard work independently of the timer.

[optimizer]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Optimizer/macOS/EngineOptimizer.swift

A background page can be frozen or discarded by the engine while its Ody page
stays. The app says which pages it no longer wants and for how long. The
engine says whether touching one is safe, does it, and reports what actually
happened. See [why the policy is on by default](#on-by-default)
for the measurements and their limits.

## Where it lives

| Files | Layer | Holds |
| --- | --- | --- |
| `core/public/page.h` | Core | `Lifecycle`, `LifecycleBlock`, `LifecycleAnswer` and the page's five lifecycle members. |
| `core/browser/page_lifecycle.h`, `.cc` | Core | The reading of Chromium's state, the eligibility checks and the discard. |
| `core/renderer/request_counter.h`, `.cc`, `core/browser/request_hold.h`, `.cc` | Core | The count of a page's [requests in flight](#requests-in-flight): a counter in each renderer that can hold new requests back, and the question that adds up a page's frames and keeps a zero standing. |
| `core/browser/page_connections.h`, `.cc` | Core | The [open sockets and shared workers](#sockets-and-shared-workers) of a page. |
| `core/browser/page_impl.mm` | Core | The page's freeze vote and the reload of a discarded page. |
| `core/objc/ODYCore.h`, `.mm` | Core | `ODYPageLifecycle`, `ODYPageLifecycleOutcome` and the same members on `ODYPage`. |
| `odk/Sources/ODK/PageLifecycle.swift`, `Page.swift` | ODK | `PageLifecycle`, `LifecycleBlock`, `LifecycleOutcome` and the protocol members. |
| `odk/Sources/ODKLive/ChromiumPage.swift`, `ChromiumPageLifecycle.swift` | Live adapter | The mapping from Core. |
| `odk/Sources/ODKStub/StubLifecycle.swift`, `StubPage.swift` | Stub | A [stand-in](../engine-stub/README.md#stub-lifecycle) that refuses and recovers. |
| `ui/Sources/Ody/Features/Windows/LiveLifecycle.swift`, `WindowCoordinator+Lifecycle.swift` | `OdyApplication` | The app's own holds and the one path to a page's requests. |
| `ui/Sources/Ody/Features/Optimizer` | `OdyApplication` | `OptimizerSettings`, `BackgroundPolicy` and `BackgroundOptimizer`. `UsageClock`, the [time a page is charged](#the-usage-clock). `KeptHosts` and `KeptSites`, the [sites kept active](#sites-kept-active). |
| `ui/Sources/Ody/Features/Optimizer/macOS` | `Ody` | `EngineOptimizer`, which reads the preferences, follows the switch and runs the sweeps. `UsageActivity`, which says whether the Mac is in use. `KeptSiteSwitch`, the Site Controls row's state. |
| `ui/Sources/Ody/Features/Settings/macOS/MemorySaverPreferences.swift` | `Ody` | The Performance section of Settings ▸ Advanced. |
| `ui/Sources/Ody/Features/Navigation/macOS/SiteSettingsSection.swift` | `Ody` | The Memory Saver row in Site Controls. |

## Six different endings

| Event | Who decides | What ends | What stays |
| --- | --- | --- | --- |
| Freeze | The engine, while the app's vote stands and nothing blocks | The page's tasks | The renderer and everything in it. Showing the page thaws it |
| Discard | The engine, when the app asks or under memory pressure | The renderer and what only it held: form values, scroll position, script state | The Ody page, its ID, holder, consumer, history and tab. The tab gets a new engine session ID |
| Release | `WindowCoordinator` | The Ody page | The saved tab and its session link |
| Crash | Nobody | The renderer | The page, with `crash` set |
| Close | The user, and the page's own leave check | The page and an ordinary tab's row | An Archive entry |
| Auto-archive | `AutoArchive`, by a tab's age | A tab's row | An Archive entry |

The optimizer performs the first two only. It never releases, closes or
archives. Arc's optimizer also closes tabs after 36 hours. Ody does not, as
closing is destructive and belongs to Auto-archive, whose rule the user sets.

## State

`Page.lifecycle` is `.active`, `.frozen` or `.discarded`, and a change arrives
as an ordinary state change of the page.

- **Discarded** comes from Chromium's tab lifecycle unit, which also reports
  the change.
- **Frozen** comes from the page's own node in Chromium's performance manager.
  The lifecycle unit keeps the frozen state of a renderer that a discard took,
  so a page that was frozen, discarded and loaded again read as frozen there
  while it was running and on screen. Seen on the live engine. Core observes
  the node for the same reason: the unit reports no change when its stale
  value happens to match.

In Chromium 159 a discard replaces the tab's `WebContents` with an empty one
that keeps the history. Core rebinds the same page to it, so `Page.id`, the
holder in the content index and the event stream are unchanged. The engine's
session ID changes. The app reads `tabSessionID` only when it captures the
session links, so the saved link follows.

### Recovery

Brief 42 found two defects on the live engine at `751ba6d8` and fixed both in
Core.

1. **A discarded page never loaded again.** Chromium reloads one when its tab
   strip focuses the tab, which Ody's windows do not go through. Selecting the
   tab, in its own window or after a handoff to a second one, left a blank
   page with `lifecycle` still `.discarded`. Only an explicit Back loaded it.
   `activate()` now loads a discarded page, and so does the page becoming
   visible, for a pane that is shown without being activated and for a page
   Chromium discarded under pressure in a window that was covered.
2. **The reloaded page stayed hidden.** The replacement view starts hidden,
   so the page loaded and reported `visibilityState` as `hidden`: no paint,
   no timers at full rate. The rebind shows the view.

`isReadyToDisplay` is cleared by a discard, so the window shows its
placeholder until the reloaded page paints, as for any page that has not
painted.

## Requests

`discard()` and `voteToFreeze()` answer with a `LifecycleOutcome`.
`requestsInFlight()` answers with a count, or with nothing when the engine
cannot tell.

| Outcome | Meaning | The policy's next step |
| --- | --- | --- |
| `done` | The renderer is gone, or the vote stands | Nothing |
| `refused` | Something protects the page, and the answer names it | Ask again after `retryAfter` |
| `unknown` | The engine has no node, no live state or no policy for the page, or its answer names no reason | Skip, and ask again after `retryAfter` |
| `failed` | Nothing was against a discard and the engine still did not do it | The same |

A freeze is a vote, not a command. Chromium freezes a page when every page it
shares a browsing instance with has a vote and none has a reason against it,
and thaws it when one appears. `holdsFreezeVote` says the vote stands and
`lifecycle` says whether the page is frozen yet. A discard ends the vote with
the renderer.

### What the engine protects

| Block | Chromium's reasons behind it | Freeze | Discard |
| --- | --- | --- | --- |
| `visible` | Visible, or the active tab of its browser | ✓ | ✓ |
| `recentlyVisible` | Hidden for less than five minutes | ✓ | |
| `playback` | Audible now or in the last minutes, picture-in-picture | ✓ | ✓ |
| `capture` | Camera, microphone, window or display capture, mirroring | ✓ | ✓ |
| `connection` | WebRTC, USB, Bluetooth, HID, serial. Ody's own: a WebSocket or WebTransport session the document opened | ✓ | ✓ |
| `unsavedInput` | Form interaction, user edits, a `beforeunload` handler | | ✓ |
| `pendingWork` | A Web Lock or IndexedDB lock, loading, title or icon updates while hidden. Ody's own: a request in flight, a shared worker the page is connected to | ✓ | ✓ |
| `notifications` | The site may show notifications | ✓ | ✓ |
| `devTools` | Developer tools are attached | ✓ | ✓ |
| `optedOut` | The site is on the engine's exception list, an origin trial opt-out, an extension | ✓ | ✓ |
| `unsupported` | Not a tab, no main frame, a PDF, an internal or invalid address | ✓ | ✓ |
| `discarded` | Already discarded | ✓ | ✓ |
| `discardAttempted` | A discard was tried on this document before | | ✓ |

Choices made here, each Ody's own where Arc's engine policy was not traced:

- **A discard asks as Chromium's Memory Saver does**: a proactive discard that
  ignores how recently the page was visible, since the caller owns the idle
  rule. Core first collects every reason, so a refusal names all of them.
- **Reasons that stop a freeze because the page is doing work also stop a
  discard.** Chromium's discard check does not look at WebRTC, HID and serial
  connections, Web Locks, IndexedDB locks or loading. A page holding one is
  refused.
- **A `beforeunload` handler stops a discard.** A discard runs no unload
  handlers, and a page that registered one has said it may have something to
  lose. This is wider than Chromium, which looks only at form interaction.
- **Freezing skips Chromium's most-recently-used exemption.** The app decides
  which pages are recent.
- **A debugger stops a freeze too.** Chromium's freezing policy does not look
  at developer tools. A page someone is inspecting would stop under them, so
  the freeze answer adds `devTools` when a debugger is attached, whether it is
  Ody's own developer tools or a remote client.
- **Requests in flight are asked of the renderer.** The browser side records
  nothing for them, as the next section says. A freeze asks too, since the
  follow-ups of 2026-12-28.
- **A socket or a shared worker stops both.** Chromium records neither for a
  freeze or a discard. [Sockets and shared workers](#sockets-and-shared-workers)
  has the rule.

### Requests in flight

Chromium 159 keeps a page that waits on a fetch eligible for its back-forward
cache, so it records no feature for one, and its discard check reads none.
Before this a page with a request in flight was discarded and the request
lost.

The count is taken where the requests are made. Each renderer process counts
its requests per frame, and `Page::CountRequests` asks every live frame of the
page and adds the answers. A discard and a freeze vote both wait for that
answer:

| Answer | The discard | The freeze vote |
| --- | --- | --- |
| `0` | Goes ahead, through the same eligibility check as before | The same |
| One or more | `refused`, naming `pendingWork` | The same |
| None | `unknown`. The policy asks again after `retryAfter` | The same |

There is no answer when the page has no live renderer or is closing, when a
frame does not reply within two seconds, and when a navigation starts or a
frame is created, deleted or swapped while the question is out. An answer
from before such a change describes another document.

**A zero is held.** Until the follow-ups of 2026-12-28 the answer was a
snapshot: a request that started after the renderer answered and before the
discard landed was lost with the renderer, in a gap measured at 9 to 15 ms.
Now a frame that answers zero also stops starting requests. Its throttle
defers each new one in `WillStartRequest`, so nothing has left the renderer,
and the count and the hold are taken under one lock, so no request can slip
between them. The hold ends when the first of these happens:

| The hold ends | Then |
| --- | --- |
| The discard lands | The renderer is gone, and the deferred requests with it. None was sent |
| The browser lets go: the page votes to freeze, is asked again, moves to another window or is unbound, or the standing second runs out | The asking pipe closes and the deferred requests start |
| The frame is shown | They start at once, so a page brought forward does not wait |
| Three seconds pass in the renderer | They start. This is the backstop for a browser that never lets go |
| The frame goes | Nothing is left to start |

In the browser the answer is a `RequestHold` the page owns. It **stands**
once every frame answered zero and until one second later, a navigation
starts or a frame is created, deleted or swapped. `Page::Discard` discards
only while a zero stands. Without one it still names every block it finds and
otherwise answers `unknown`, so no caller can discard a page it did not count.

**A frozen page is thawed first.** A frozen renderer does not answer the
count: seen on the live engine, where a frozen page was never discarded at
all, on this branch and on `main` before it. `WindowCoordinator.discard`
releases the page's vote and waits up to two seconds for the page to run
again. It then checks that it still has the same page and that no window
wanted the content during the wait, and only then asks. What follows depends
on the count:

| After the thaw | The vote |
| --- | --- |
| Zero requests and the discard happens | Ended with the renderer |
| Zero requests and the engine refuses the discard | Given back at once, so the page is awake only for the attempt |
| Requests in flight, or no answer | Not given back. A vote is cast only after a zero count, here as anywhere. The policy asks the page to vote at its next sweep, as it holds none |
| The content was wanted during the wait | Not given back, and nothing is asked |

`WindowCoordinator.discard(_:)` and `freeze(_:)` are the only callers and are
asynchronous for this. Each reads the app's holds first, asks, and after the
answer checks that its task was not cancelled, that the index still holds the
same page for the content and that no window asked for the content
meanwhile. Any of those gives `unknown` and no request. `BackgroundOptimizer.sweep`
runs one sweep at a time, and before each action checks that the policy was
not turned off or on since the sweep began, that the page was not wanted
since then and that its site is not kept active.

| Counted | Until |
| --- | --- |
| `fetch`, `XMLHttpRequest`, images, scripts, styles and other subresources of a frame | The loader ends: the response body was read to its end, cancelled or failed, or the request was aborted |
| A request made by a dedicated worker of a frame | The same, or the worker ends |
| An event stream | It is closed |
| A beacon | The response arrives |
| Requests of subframes, same-site or in another process | The same, each asked of its own renderer |

| Not counted | Why |
| --- | --- |
| WebSocket and WebTransport | They do not go through the loader a throttle joins. [The socket rule](#sockets-and-shared-workers) covers them instead |
| Requests of a shared worker | They belong to no frame. A page connected to one is refused whole, by the same section |
| Requests of a service worker | They belong to no frame, and the worker outlives the page: a discard of the page does not end it |
| Loads the browser process makes for the page, a navigation included | A navigation is covered by Chromium's own loading reason, `pendingWork` |

Two properties follow from where the count sits:

- **A response nobody reads keeps its count.** The count ends when Blink's
  loader ends, and a `fetch` whose body is neither read nor cancelled keeps
  its loader. Such a page is refused for as long as the response object lives.
  That is the safe direction, and a page that does this is never frozen or
  discarded by the policy.
- **A held request waits.** A page asked while hidden and then left alone
  starts its deferred requests at most three seconds late. That cost falls
  only on a page the policy asked and then did not discard.

### Sockets and shared workers

Chromium 159 counts a WebSocket and a WebTransport session as no reason
against a freeze or a discard, and `main` discarded and froze pages with one
open: seen on the live engine, where the server lost its connections. The
browser cannot see whether a socket is still open, as the network service
holds it, so the rule is by document and conservative.

- **A document that opened a socket is kept.** Core marks the document when
  it asks for a WebSocket (`WillInterceptWebSocket`) or a WebTransport
  session (`WillCreateWebTransport`), whether or not the connection then
  succeeds. A marked document in any frame of the page refuses a freeze and a
  discard with `connection`, and a page that held a freeze vote loses it when
  the mark is set.
- **The mark lasts as long as the document.** It stays after the socket
  closes, across a same-document navigation and across a move to another
  window. It goes with the document: a navigation to a new document leaves a
  page that can be frozen and discarded again. A document restored from the
  back-forward cache is the same document and keeps its mark.
- **Where the socket was opened.** A subframe's socket marks the subframe's
  document and so holds the page. A dedicated worker's socket marks the
  document that owns the worker. A socket a shared or service worker opens
  names no frame and marks nothing.
- **A page connected to a shared worker is kept**, with `pendingWork`,
  whether the worker is its own or one a dedicated worker of it started. The
  performance manager's graph names a frame's workers. A shared worker's
  requests and sockets cannot be told apart by page, so the page is kept
  whole while the worker is there.
- **A service worker holds nothing.** It is not the page's: it outlives it,
  and a discard of the page leaves it running.

The cost is a page that opened one socket long ago and closed it: it is
never frozen or discarded until it loads a new document. That is the price of
not being able to see the socket.

### What the app protects

`WindowCoordinator.freeze(_:)` and `discard(_:)` are the only callers. They
answer from the content index before the engine is asked, and again after
the count, as the main actor ran other work meanwhile.

| Hold | When |
| --- | --- |
| `presented` | Any window presents the content, as a pane or the selected tab, or a Peek is anchored at it |
| `moving` | The page is being made, transferred, or a handoff is waiting |
| `closing` | The page or its window is closing |
| `leaving` | A quit is in progress, or the page's window is asking its pages to leave |
| `keptActive` | The page's committed or pending address is on a [site kept active](#sites-kept-active) in its profile |

A page under an app hold is refused and loses any vote. `ensure` and `handOff`
release the vote and stamp the content as wanted once the request goes ahead,
and `requestClose` releases the vote before the leave check, so a frozen page
can answer. A request answered `.unavailable` or `.ineligible`, such as one
from a window of the other kind of context, leaves the stamp and the vote as
they were. Requests and the index
are read and written on the main actor in one turn, so a request cannot
interleave with a handoff. What changes later is covered by the engine: it
never freezes a visible page and loads a discarded one when shown.

## Policy

`BackgroundPolicy` is a value that turns a list of pages into actions.
`BackgroundOptimizer` builds that list from the coordinator on each sweep and
performs the actions through it. `EngineOptimizer` owns the timer and belongs
to `ApplicationScope`, started after the windows open and stopped when a quit
commits.

| Setting | Default | Preference | Source |
| --- | --- | --- | --- |
| `isEnabled` | `true` | `optimizerEnabled` | Ody's own. The [Memory Saver](#memory-saver) switch writes it. The default is `OptimizerSettings.isEnabledByDefault` |
| `interval` | 300 s | `optimizerInterval` | Arc's optimizer tick |
| `freezeAfter` | 30 min of use | `optimizerFreezeAfter` | Arc, and Dia 1.61.0 |
| `discardAfter` | 4 h of use | `optimizerDiscardAfter` | Arc, and Dia 1.61.0 |
| `fallbackAfter` | 24 h | `optimizerFallbackAfter` | Dia 1.61.0 |
| `keptRecent` | 10 | `optimizerKeptRecent` | Arc keeps its ten most recent tabs from a discard |
| `retryAfter` | 15 min | `optimizerRetryAfter` | Ody's own |

The Arc and Dia values are from static reads of their optimizers. They were
not tuned against Ody. Only `optimizerEnabled` has a setting. The others are
development overrides, read once at launch, and no setting shows them.

- A page is **used** when it is presented or when a window last wanted it,
  to the resolution of one sweep. Its idle time is counted from then on
  [the usage clock](#the-usage-clock).
- A presented page, a page on a [site kept active](#sites-kept-active) and a
  discarded page get no action.
- A page idle for `discardAfter` of use, or last used `fallbackAfter` ago by
  the wall clock, is asked to discard unless it is among the `keptRecent`
  most recently used.
- Otherwise a page idle for `freezeAfter` of use without a vote is asked to
  vote.
- A discard and a freeze vote are noted apart. A page whose discard waits
  and that holds no vote is asked to vote, so a page thawed for a discard
  that found it busy does not stay awake until the next attempt.
- A request whose last answer was not `done` waits `retryAfter` before it is
  asked again.

Auto-archive is separate and unchanged: it closes a tab's row by the tab's
age, whatever the switch and the list say.

### Memory Saver

Settings ▸ Advanced has a Performance section with one switch, Memory Saver,
on by default. The section was in General until 2026-12-31. It writes the
`optimizerEnabled` preference that `-optimizerEnabled YES` always set, so an
install that turned the policy on by hand shows the switch on.

**The default.** With nothing stored under `optimizerEnabled`, Memory Saver
is on. A stored value always wins:

| Stored | Memory Saver | Who has it |
| --- | --- | --- |
| Nothing | On | A new install, and an upgrade from a build where the switch was never pressed |
| `false` | Off, at every launch | Someone who turned the switch off, before this default or after it |
| `true` | On | Someone who turned it on |

So an upgrade with no saved choice turns Memory Saver on at its first
launch on the new build, with the thresholds it always had, and an upgrade
that had turned it off stays off. It shipped off by default until
2026-12-28, and [on by default](#on-by-default) has the decision.

Nothing is written to make it so. No default is registered and no value is
stored at launch or by a migration, so an install that never presses the
switch keeps nothing stored and follows whatever the default is. One value,
`OptimizerSettings.isEnabledByDefault`, is what everything reads when
nothing is stored: the model's `isEnabled`, the getter `EngineOptimizer`
reads and observes, the switch in Settings and the Memory Saver row in
Site Controls. The row also checks whether the site is exempt.

`EngineOptimizer` observes the preference and follows it at once, wherever
it was written:

| Change | What happens |
| --- | --- |
| Turned on | Every live page counts as used now, so nothing is frozen or discarded for what it did while the switch was off. The timer starts |
| Turned off | The timer and the sweep in progress are cancelled, every freeze vote is released, and what the policy had noted is dropped |
| Turned off while a request waits on its count | The request is not made: the coordinator answers a cancelled task with `unknown`. If it was made in the same instant, a vote it cast is released |
| Off and on again within one sweep | The earlier sweep ends at its next step. `BackgroundOptimizer.run` counts the changes, so a sweep never continues under a later setting |

A launch argument still wins over the stored value, as for any preference:
in a run started with `-optimizerEnabled YES` the switch shows on and
turning it off in Settings changes nothing until the next launch without
the argument.

A page that was discarded stays discarded when the switch goes off, and loads
when shown, as always. Turning the switch off stops Ody's own requests only.
[Pressure handling](#memory-pressure) and every engine guard stay as they
are.

### The usage clock

Dia 1.61.0 counts a tab's idle time only while the browser is in use, and
Ody does the same. A page left open on Friday is not four hours idle on
Monday morning because the Mac slept through the weekend.

`UsageClock` is a reading that advances only while the Mac is **in use**:
Ody is the frontmost application, it is not hidden, a window of it is
visible, the Mac and its displays are awake, the session is the active one,
the screen is not locked and no screen saver runs. `UsageActivity` tells
the optimizer when that changes. A page's idle time for `freezeAfter` and
`discardAfter` is the clock's reading now less its reading when the page was
last used.

- **A gap the clock was not told about counts for little.** Each step of the
  clock adds at most two sweep intervals. A sleep that sent no notice, or a
  timer that stalled, cannot charge hours to a page.
- **A page shown through a pause is not aged.** A presented page is used at
  every sweep and whenever use stops or starts again, so a page in front
  when the lid closed is as fresh after it opens.
- **The wall clock is the fallback.** A page last used `fallbackAfter` ago
  is due for a discard however little the browser was in use. This is Dia's
  24 h fallback for an idle background tab. It asks through the same path,
  so every hold of the app and the engine, the site list and the
  `keptRecent` most recent pages still apply. Dia's own exemptions for it
  were not traced, so those are Ody's.
- **There is no fallback for a freeze.** A page is asked to vote only for
  time in use.
- Use restarts at launch: a page restored at launch counts as wanted then,
  and the clock reads zero.

### Sites kept active

A profile has a list of sites that Memory Saver leaves alone. A page on one
is never asked to vote or to discard by the policy, and a vote it holds is
released. The list is one owner, `KeptSites`, with two editors:

- **Settings ▸ Advanced ▸ Performance** lists the sites of one profile, with
  a profile picker when there are several, a field to add one and a remove
  button on each row.
- **Site Controls** shows whether Memory Saver applies to the current site.
  Turn it off to add the site to the tab's profile exceptions. Turn it on
  to remove the exception.

When Memory Saver is off in Settings, the list is dimmed and the Site
Controls row reads Off and is disabled. Saved exceptions stay in place.

**Where it is stored.** `MemorySaverSites.json` in Ody's data directory,
as `{"sites": {"<profile id>": ["host", …]}}`, written whole at each change.
Deleting a profile removes its list. Nothing is written to Chromium's
preferences: see [Chromium's own Memory Saver](#chromiums-own-memory-saver)
for why Chromium's exception list is not the store.

**What is exempt.** Only the policy's own requests: `WindowCoordinator`
answers `refused: keptActive` before the engine is asked. The engine's
pressure discards, its Battery Saver freezing and its discard of a frozen
page whose memory grows are not affected, and neither is Auto-archive.

**Matching.** An entry is a host name. Only `http` and `https` pages have
one.

| Entry | Covers | Does not cover |
| --- | --- | --- |
| `example.com` | `example.com`, `www.example.com`, `mail.example.com`, on any port and either scheme | `notexample.com`, `example.com.evil.test`, `example.org` |
| `mail.example.com` | `mail.example.com`, `a.mail.example.com` | `example.com`, `docs.example.com` |
| `localhost`, `wiki.corp`, `192.168.1.10`, `co.uk` | That exact host | Anything under it |

- A host is compared in lower case and without a trailing dot.
- A subdomain is covered only at a dot boundary, and only when the entry has
  a registrable domain on the public suffix list, read through the
  `RegistrableDomain` that link routing already uses. A public suffix, a
  single-label host, an IP address and a name whose ending is not on the
  list, such as `.localhost`, `.test` or a company's own, cover themselves
  alone. So no entry can cover every site under `co.uk`, and an intranet
  host needs an entry for each name.
- **What is added.** The Site Controls row adds the page's host, without a
  leading `www.` when what is left has a registrable domain. The field in
  Settings takes a host or a whole address, drops the scheme, port, path and
  a leading `*.`, and refuses anything that is not a plain host name or an
  IP address. An internationalized name is entered in its `xn--` form, and
  an IPv6 address in brackets, as in an address: `[::1]` or
  `http://[::1]:8080/` is stored as `::1`, which is the host a page on it
  has. Without brackets it is refused, and so is one with a zone.
- **Turning Memory Saver on for a site** removes every exception that covers
  the page's host. For example, turning it on for `mail.example.com` removes
  an `example.com` exception, affecting other subdomains too.

**Navigation.** The list is asked for the page's committed address and for
the address it is loading, at each sweep and again before each request. A
page that navigates onto a kept site is exempt from its next sweep on and
loses its vote there. A page that navigates away is an ordinary page again,
with the idle time it already had. A redirect counts where it lands.

**A change applies at once**, in every window and Space of the profile:

| Change | Effect |
| --- | --- |
| A site is added | Every live page on it loses its freeze vote in the same turn, so a frozen one thaws. A request for one that is waiting on its count is not made if the count has not answered, and its answer is not noted |
| A site is removed | Its pages are ordinary again at the next sweep, with the idle time they had |
| A page on it was already discarded | It stays discarded and loads when shown. Loading it in the background would spend the memory the user asked to save. Ody's own |

**Private windows.** An Incognito window reads its profile's list, so a site
kept active in the profile is kept there too. A choice made in an Incognito
window's Site Controls is held in memory for that Incognito session, applies
only to it and is never written. It ends with the session's last window.
For a site the profile keeps active, Memory Saver reads Off in Incognito.
The row is dimmed because a private window cannot remove a profile exception.

### Chromium's own Memory Saver

Chromium 159 has a Memory Saver of its own: a second, separate policy with a
timer for each hidden tab. Ody's engine keeps that policy off, as ArcCore
does. [Patch 0060](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md)
changes one function. `UserPerformanceTuningManager::UpdateMemorySaverModeState`
hands `MemorySaverModePolicy` the disabled state at startup and at every
change of the stored switch, and no longer reads the switch. ArcCore
159.0.8154.113, in Dia 1.63.0 and in Arc 1.178.2, passes the same constant at
both places. That is from a static read of its binaries, as the rest of its
pipeline is: the timer, the eligibility check and the discard are upstream's.

What the stored switch ran before the patch, from the pinned source at
159.0.8154.113:

| | Ody's Memory Saver | Chromium's Memory Saver |
| --- | --- | --- |
| Runs in Ody | When its switch is on | Never, since patch 0060 |
| Switch | `optimizerEnabled` in Ody's preferences | `performance_tuning.high_efficiency_mode.state` in Local State, for every profile |
| Default | On, unless a choice is stored | Off (`kDisabled`). No feature turns it on |
| Turned on by | Settings ▸ Advanced | `chrome://settings/performance`, an enterprise policy, or a Local State that already holds it |
| Timer | The sweep, on the usage clock | One timer per tab from when it is hidden: 2, 4 or 6 hours by `high_efficiency_mode.aggressiveness`, not counting time asleep. A tab shown again more than 15 times (5 at the longest setting) gets none |
| Acts on | Pages in the content index | Every tab of the engine. An Ody page is one, as Core discards it through the same tab handle |
| Asks | `Page::Discard`: Ody's holds, the request count, sockets, shared workers, `beforeunload`, then Chromium's eligibility | Chromium's eligibility only |
| Site list | `MemorySaverSites.json` | `performance_tuning.tab_discarding.exceptions_with_time` and `exceptions_managed`, in each profile's preferences |
| Freezes | Yes, by vote | No |

**Why it is off.** The two policies did not know of each other. With
Chromium's switch on, a hidden tab was discarded after its hours whatever
Ody's switch said, whether or not its site was kept active in Ody, whether
or not it was among the ten most recent, and without Ody's request count,
socket, shared worker and `beforeunload` rules. A user who turned Memory
Saver off in Ody, or kept a site active there, still lost the tab. That was
[seen on the live engine](#memory-saver-controls) before the patch, and
[not seen after it](#chromiums-timer-off).

**Where it is off.** At the one call that turns the policy on. The policy
starts a timer only while it is enabled, so none is ever started, and the
rest of it is as upstream wrote it.

What the patch leaves alone:

- **The stored values.** Ody writes none of Chromium's preferences and
  clears none. A Local State that holds the switch and its level keeps
  them, and a change to either is still observed and answered with the
  disabled state. So no profile is rewritten, and an engine without the
  patch would act on what is stored. An enterprise policy that sets the
  switch sets only the stored value too.
- **Ody's own discards and freeze votes.** Core asks `PageDiscardingHelper`
  and `DiscardEligibilityPolicy` itself and votes through the freezing
  policy. Neither asks whether Chromium's Memory Saver is on.
- **Chromium's exception list.** A site on it is still refused by the engine
  as `optedOut`, for Ody's discard and, as Chromium 159 has freezing follow
  that list, for Ody's freeze vote. It still keeps a page from a pressure
  discard and from the Battery Saver freeze. Ody stores its own exceptions
  separately to preserve the engine's pressure handling.
- **What neither switch reaches.** The engine discards the least important
  eligible tab under critical memory pressure, discards a frozen page whose
  memory keeps growing, and under Battery Saver freezes a hidden page that
  uses much CPU without any vote. Each is its own policy object. None of
  them asks Ody's switch or list.
- **A discard something asks for.** An extension's `chrome.tabs.discard`
  asks the window's tab list, and the links on `chrome://discards` ask the
  discarding helper. Neither goes through the policy.
- **Readers of the stored switch that discard nothing.** Chrome's Memory
  Saver chip, its surveys, the feedback log and the metrics provider read
  the preference. Ody builds none of Chrome's location bar, and the patch
  does not touch them.

**The settings page.** `chrome://settings/performance` showed a Memory
section with the switch and its three levels. Pressing them would now change
a stored value that does nothing, so
[patch 0061](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md)
leaves that section out of the page. The General section stays, and with it
"Always keep these sites active", the editor of Chromium's exception list,
which does what the bullet above says. The element and its strings are
still built, as taking them out would touch the page's tests and string
tables for no visible gain. This one is Ody's own: ArcCore's settings bundle
still has the Memory section in the page, and whether Arc or Dia opens that
page at all was not traced.

Ody's Memory Saver is then the only proactive policy, and with its switch
off nothing is proactive.

### Memory pressure

Pressure handling stays Chromium's and is not driven by the app. Chromium 159
discards the least important eligible tab when the system reports critical
pressure, and discards a frozen page whose memory keeps growing. Both use the
engine's own eligibility, and the pressure path protects a page hidden for
less than ten minutes. Both arrive as a `lifecycle` change and recover through
the same load on activation and on becoming visible. They were not provoked in
a run.

## Decisions kept from the source

The sources carry no comments. What would stand beside a member is kept here.

- **`PageImpl::LoadIfDiscarded`**: Chromium reloads a discarded tab from its tab strip's focus, which an Ody window never calls. `SetNeedsReload` and `LoadIfNecessary` are the navigation controller's own reload of an entry it kept.
- **`PageImpl::Rebind`**, at `hidden = NO`: The empty `WebContents` of a discard is created hidden, and its view with it. Ody attaches the view itself and nothing else shows it.
- **`PageImpl::Rebind`**, at `ready_to_display_ = false`: The replacement has painted nothing.
- **`PageImpl::Unbind`**, at `freeze_vote_.reset()`: A vote belongs to the `WebContents` it was made for.
- **`GetPageLifecycle`**: Frozen is read from the page node, as the tab lifecycle unit keeps the frozen state of the renderer a discard took.
- **`LifecycleRelay::OnPageLifecycleStateChanged`**: Posted, as Chromium's own observer does, so the app is not called from inside a graph notification.
- **`DiscardPage`**, at `KeepsWorkAlive`: Ody's own, above.
- **`HasBeforeUnloadHandler`**: Ody's own, above. Every frame of the page is asked.
- **`ODYPage discardWithBlocks:`**: The blocks come back as an index set of `ody::LifecycleBlock` values. The framework exports its Objective-C classes by an explicit list, and an enum with an out-parameter adds none.
- **`LifecycleBlock`** in ODK: Raw values in the order of Core's enum.
- **`LiveLifecycle`, `LifecycleHold`, `LifecycleAnswer`**: The portable target names no ODK type, so it has its own. `LifecycleHold` adds the app's four holds to the engine's blocks.
- **`WindowCoordinator.isPresented`**: Every window is asked, not only the holder: a shared tab can be selected in a window that shows its placeholder.
- **`WindowCoordinator.wantedAt`**: When a window last asked for the content. A sweep sees only whether a page is presented at that moment, and this catches a page shown and left between two sweeps.
- **`WindowCoordinator.index`**, at `didSet`: A stamp lives as long as its index entry. Entries end on several paths, a cancelled or failed creation and a change of role among them, so the stamps are pruned where the index changes and not at each of those paths. `ensure` stamps only once an entry exists and only on a path that goes ahead: the holder asking again, a join, a handoff or a new reservation.
- **`BackgroundPolicy.actions`**, at `keptRecent`: Counted over every page, presented ones too, as Arc's most recent tabs are.
- **`CountingThrottle`**: A URL loader throttle has no hook for a request that completes, only for the steps before it. Its lifetime is the loader's, so the count is taken in the constructor and given back in the destructor.
- **`CountingThrottle::DetachFromCurrentSequence`**: Empty, as the throttle holds only its frame token and the counts are behind a lock. A worker's throttle is created on one thread and destroyed on another.
- **`CountRequest`**: A request without a frame token, a service or shared worker's, gets no throttle.
- **`Requests::Hold`**: Counts and holds under the same lock a new request takes to be counted, so a request is either in the answer or deferred.
- **`CountingThrottle::WillStartRequest`**: Defers a request that starts under a hold and resumes itself when the hold's time is up, as nothing else would. A request deferred here has not reached the network. The first ones of a held frame wait for the hold's end, and each has its own timer because a throttle can outlive the frame's entry.
- **`kHold`** in `request_counter.cc`, three seconds: Longer than the browser's answer and standing time together, so the browser decides when a hold ends and this only bounds a browser that does not.
- **`PageOperations::CountRequests`** in the renderer: A zero is tied to the pipe that asked. The browser closes that pipe to let go, and `WasShown` lets go too.
- **`RequestHold`**: Owned by the page. It ends on the first of a busy answer, the two-second timer, a disconnected frame, a change of the page's frames and the standing second. Frames are collected before the first question so a reply that arrives at once cannot finish the count early. Ending it closes the pipes, which is what releases the renderers.
- **`PageImpl::Discard`**, at `counted`: A discard without a standing zero is not made, whoever asks.
- **`PageImpl::VoteToFreeze`**, at `request_hold_.reset()`: The count before a freeze vote has done its work once the vote is cast, and the page should not sit with its requests held.
- **`SocketUse`**: A mark on the document, so it ends with it. Chromium reports a socket's request and nothing about its end.
- **`NoteSocket`**: A dedicated worker has no frame of its own, and the hook gives the frame that owns it. A null frame, a shared or service worker's, marks nothing.
- **`ContentBrowserClient::WillInterceptWebSocket`, `WillCreateWebTransport`**: The two calls content makes for every socket a frame asks for. Chrome's answer is passed on unchanged.
- **`UsesSharedWorker`**: Asks the performance manager's graph, the one place that names a frame's workers. A dedicated worker's own workers are followed, as a shared worker can be started from one.
- **`PageImpl::OnSocketOpened`**: A page that votes to freeze and then opens a socket would freeze with it open. The vote goes and the app is told.
- **`WindowCoordinator.thaws`**: A bounded wait, twenty tenths of a second, as the engine thaws in its own time and reports it as a state change of the page.
- **`WindowCoordinator.discard`**, at `voted`: A page thawed for a discard that the engine refused gets its vote back. It is reached only after a zero count, in the same turn, so nothing can have wanted the page since.
- **`WindowCoordinator.discard`**, after `thaws`: The wait is a suspension like the count's, so the page and its stamp are compared with what they were before it. `busy` takes its own stamp afterwards and would not see a want that came and went during the wait.
- **`BackgroundPolicy.noted`**: Keyed by the action, not the page, so a refused discard does not keep a page from its freeze vote and a refused vote does not delay a discard.
- **`BackgroundOptimizer.sweep`**, after each request: A freeze now suspends too, and the setter that releases every vote can run meanwhile. A vote cast after that is released there.
- **`BackgroundOptimizer.run`**: Counts the changes of the switch. `isEnabled` alone cannot tell a sweep that the policy was turned off and on again while it waited.
- **`BackgroundOptimizer.setEnabled`**: Turning on stamps every live page as used now, so time spent with the switch off is never charged. Turning off releases every vote. Both drop what the policy noted, as a new `BackgroundPolicy` is made.
- **`BackgroundOptimizer.setInUse`**: A presented page is stamped at the edge too, so a page in front when use stopped is not aged by the pause, and one in front when it starts again begins fresh.
- **`BackgroundOptimizer.uses`**: Each page's last use as a date, for the fallback and the order of recent pages, and as a clock reading, for time in use. Pruned to the live pages at each sweep.
- **`BackgroundOptimizer.page`**, at `wanted > use.at`: A want between two sweeps is stamped with the reading of this sweep, as the reading at the want is not known. It errs toward a fresher page.
- **`BackgroundOptimizer.page`**, at `isKept`: A page that navigated onto a kept site while frozen loses its vote at the next sweep.
- **`BackgroundOptimizer.keptSitesChanged`**: Asks every live page, as an entry covers subdomains and each page has two addresses.
- **`BackgroundOptimizer.sweep`**, at `names(.keptActive)`: A refusal for a kept site is not noted, so a site taken off the list is asked at the next sweep and not after `retryAfter`.
- **`BackgroundPolicy.actions`**, at `isDue`: The fallback is wall-clock time since the last use and only makes a discard due. Everything after it is the same path.
- **`OptimizerSettings.enabledKey`**: The one name the engine optimizer, the Settings switch and the Site Controls row read.
- **`OptimizerSettings.longestStep`**: Two sweep intervals. A sweep steps the clock once per interval, so a longer step means the process did not run.
- **`UsageClock`**: A reading that only grows. Idle time is a difference of two readings, so nothing has to be corrected when use stops.
- **`UsageClock.advance`**, at `max(0,`: A wall clock set back adds nothing.
- **`UsageActivity`**: Dia's conditions as its static read gave them: frontmost, visible, awake, unlocked, no screen saver. The lock and screen saver notices are distributed notifications macOS posts without a public constant.
- **`UsageActivity.Pause`**: A set, as pauses overlap: the screen locks and then the display sleeps, and waking the display does not unlock it.
- **`UsageActivity.isInUse`**: False until the first reading, and Ody is active by the time the optimizer starts.
- **`EngineOptimizer.init`**, at `defaults.observe`: The preference can be written by the switch, by `defaults` or by a launch argument. Observing it gives one path for all of them. The handler hops to the main actor, as a change made by another process arrives off it.
- **`UserDefaults.optimizerEnabled`**: Key-value observing needs a property with the key's own name. It answers `OptimizerSettings.isEnabledByDefault` when nothing is stored and `bool(forKey:)` otherwise, which is what reads a launch argument's `YES` or `NO`.
- **`EngineOptimizer.follow`**: Cancels the sweep task before it tells the optimizer, so a request waiting on a count sees a cancelled task. The timer runs only between `start()` and `stop()`, as before.
- **`KeptHosts.host`**: Only `http` and `https` pages have a site. Lower case and without a trailing dot, so `Example.COM.` is `example.com`.
- **`KeptHosts.entry(from:)`**: Parsed as a URL, so a scheme, port, path and user name fall away. What is left must be letters, digits, hyphens and underscores between dots, or an IPv6 address.
- **`KeptHosts.entry(for:)`**: `www.` is dropped only when the rest has a registrable domain, so `www.example.com` is stored as `example.com` and a host named `www.localhost` stays whole.
- **`KeptHosts.covers`**: The dot is part of the suffix, so `notexample.com` is not under `example.com`. The registrable domain is asked of the entry, not the host.
- **`KeptSites.saved`, `unsaved`**: Saved entries by profile, and an Incognito session's own by context. Only `saved` is written.
- **`KeptSites.setKept`**: Turning Memory Saver on for a site removes every covering entry. In an Incognito context it touches `unsaved` only, which is why the row is disabled there for a site the profile keeps.
- **`KeptSites.init`**: Reads the file once. Nothing is pruned at launch: the engine has not listed every profile when the application scope is made, and a prune there emptied the file on the live engine. A profile's list goes with `forget`, from `removeProfile`.
- **`KeptSites.endPrivateSessions`**: Called where the stores change, with the contexts that have no store left.
- **`KeptSites.changed`**: The optimizer's hook. The views read the observable properties.
- **`LivePage.addresses`**: The committed address and the one being loaded. A page on its way to a kept site is kept, and so is one on its way off it until the navigation commits.
- **`WindowCoordinator.keepsActive`**: A closure, so `Features/Windows` does not name the optimizer's list.
- **`LifecycleHold.keptActive`**: An app hold like the other four, so the two request paths refuse a kept page whoever asks.
- **`KeptSiteSwitch.isSetByProfile`**: True only in an Incognito window, where the profile's entry cannot be changed.
- **`MemorySaverPreferences`**: Ody's own section, words and layout. Arc has no such setting and Dia's was not copied. The list is dimmed and disabled while the switch is off and is kept. In Advanced, above More Settings…, since 2026-12-31. Its switch names the switch style itself, as Advanced sets none for what it holds.
- **`MemorySaverPreferences.body`**, at `.popover(isPresented: $showsInfo) {`: The words say what Memory Saver is for and that an unloaded tab reloads. They leave out the pause and [what the engine protects](#what-the-engine-protects).
- **`MemorySaverPreferences.profile`**: The first profile until one is chosen. The picker shows only with more than one profile. The caption says each profile has its own list, with one profile too.
- **`KeptSitesList.body`**, at `.onExitCommand`: Ody's own. Escape ends editing in the site field and keeps what was typed. It arrives as the text system's cancel command, after an input method has had the key.
- **`SiteSettingsSection.body`**, at `Memory Saver`: The row reads On only when the global switch is on and the site has no exception. Its tooltip explains why a disabled row reads Off.
- **`StyleSheetRequest`** in `page_operations.cc`: One request owns its endpoint until a reply, a process exit or the deadline.
- **`StyleSheetRequest::OnDeadline`**: A crash can close the pipe before Chromium reports the process exit, so a closed pipe at the deadline is reported as disconnected and not as timed out.
- **`GetFreezeAnswer`**, at `IsDebuggerAttached`: Ody's own, above.
- **`WindowCoordinator.discard`**, after the `await`: The main actor ran other work while the renderer answered. The page, its index entry and its stamp are compared with what they were, and a cancelled task stops there.
- **`BackgroundOptimizer.isSweeping`**: A sweep now suspends at each discard, and the timer can fire again before it ends.

## Exercising it

Every run used a renamed copy of the bundle with its own data directory, the
mock keychain and pages served from a local server on `*.localhost`, which
Chromium treats as a secure context. A debug-only probe, compiled into scratch
builds and never committed, performed the steps through the window scopes and
the coordinator and wrote each page's state after them. Each test page sent a
beacon on load, on a visibility change and on a timer with its own load count
in `sessionStorage`, `document.wasDiscarded`, `visibilityState`,
`document.hasFocus()` and its history length, so the server's log gave the
page's side.

The live engine was this worktree's own build of Chromium 159.0.8154.113 with
the branch's Core. `OdyStub` and `OdyLive` build in debug and release. The
probe is debug-only, so the release builds were only started: each ran on
scratch data with the policy enabled and short thresholds, the live one for
52 s with its selected page loaded, visible and still running, the stub for
20 s, and both were stopped from outside.

### Brief 42

Two background tabs with two history entries each, both holding 40 MB.

| Check | Before the fixes | After |
| --- | --- | --- |
| Discard two background pages | 7 renderers to 5, renderer footprint 317 MB to 119 MB | 313 MB to 116 MB |
| Select one in its own window | Blank and `.discarded` until the 17 s wait ran out | Loading within 62 ms, `.active`, painted |
| Back, then forward | The Back was the first thing that loaded the page | Both work, both entries kept |
| Select the other in a second window | Blank and `.discarded` | Handed off, loading within 92 ms |
| The reloaded page's own view | Not reached | `wasDiscarded` true, one more load, `visibilityState` `visible` after the second fix and `hidden` before it |
| Focus | Not reached | In a key window the page is first responder, `hasFocus` is true and the document reports focus, in the original window and after a handoff |
| Page ID, content count, Archive | Unchanged | Unchanged, nothing closed or archived |
| Discard it again while discarded | Answered `unsupported` | `refused: discarded` |
| Quit with a tab discarded, relaunch | Not run | The tab came back with both history entries, as an undiscarded one beside it did |

The stub ran the same steps for the paths it has: refusal of a presented
page, discard, a second discard, and recovery in the same window and after a
handoff.

### Brief 43

On the live engine, every page in the background of one window unless noted:

| Page | Discard | Freeze vote |
| --- | --- | --- |
| Playing audio | `refused: playback` | `refused: playback` after five minutes hidden |
| `getUserMedia` with fake devices | `refused: connection` | `refused: connection` |
| An open `RTCPeerConnection` | `refused: connection` | `refused: connection` |
| Holding a Web Lock | `refused: pendingWork` | `refused: pendingWork` |
| Updating its title while hidden | `refused: pendingWork` | — |
| A scripted edit in a text field | `refused: unsavedInput` | — |
| A `beforeunload` handler | `refused: unsavedInput` | — |
| A fetch that never completes | **`done`** | — |
| Selected in this window | App `refused: presented`, engine `refused: visible` | App `refused: presented` |
| Selected in a second window | App `refused: presented`, engine `refused: visible` | App `refused: presented` |
| Either pane of the selected split | App `refused: presented`, engine `refused: visible` | App `refused: presented` |
| Both panes of a split in the background, then the split selected | `done` for each, and both loaded again when shown | — |
| Plain, hidden for under five minutes | `done`, then recovered in the second window in 55 ms | `refused: recentlyVisible` |
| Plain, hidden for over five minutes | `done` | `done`, frozen within 20 s |
| Frozen, then selected | — | Thawed and its vote released |
| Frozen, then discarded, then selected | `done`, loaded again, `.active` | The vote ended with the discard |
| Discarded | `refused: discarded` | `refused: discarded` |

Under five minutes hidden each vote also named `recentlyVisible`. The capture page answered `connection` and not `capture`: with fake devices in
a background page the engine reported no camera or microphone in use, and the
stream's connection protected it. The cause was not followed further.

On the stub: presented in its own and in another window, both panes of a
split, `busy.`, `form.` and `unknown.` hosts, a vote, its release on show,
discard, a repeated discard, recovery after a handoff and of both panes of a
discarded split.

### Brief 44

The stub ran a sweep with short thresholds: eligible pages were frozen, then
discarded, refused and unknown ones were kept and asked again after the retry
time, presented ones were untouched, and a discarded one loaded when selected.

The live comparison used one workload: eight background tabs that each hold
60 MB, one each playing audio, capturing with fake devices, holding an
`RTCPeerConnection` and holding a Web Lock, the tab the launch opens and one
selected tab. After loading it sat for eight minutes, then every tab was
selected in turn. The baseline is the build at `751ba6d8`. The candidate is
this branch with the policy enabled by launch arguments and thresholds short
enough for the run: a sweep every 20 s, a vote after 60 s, a discard after
360 s, a retry after 60 s and seven recent pages kept.

| Measure | Baseline `751ba6d8` | Branch, policy enabled, default thresholds | Branch, policy enabled, short thresholds |
| --- | --- | --- | --- |
| Footprint after loading | 1136 MB, 17 renderers at 803 MB | 1146 MB, 17 at 801 MB | 1143 MB, 17 at 801 MB |
| Footprint after eight minutes | 1095 MB, 15 renderers at 788 MB | 1100 MB, 15 at 784 MB | 574 MB, 8 at 263 MB |
| State after eight minutes | Every page running | Every page active, no request made | Six 60 MB tabs and the launch tab discarded, two 60 MB tabs frozen, the four protected tabs and the selected tab active |
| Selecting a running tab | 38–60 ms, no load | 34–73 ms | 36–59 ms |
| Selecting a frozen tab | — | — | 61 and 67 ms, thawed, no load |
| Selecting a discarded tab | — | — | 64–84 ms until loaded and painted, one load each with `wasDiscarded` true |
| Footprint after selecting every tab | 1181 MB | 1191 MB | 1132 MB, the launch tab still discarded |
| Protected tabs | One load each | One load each | One load each, never frozen or discarded |
| Tabs, Archive | 14, empty | 14, empty | 14, empty |

Footprint is the sum of `phys_footprint` over the app's processes. The
selection time is from the select to the page being loaded and ready to
display, from a local server, so a discarded tab's time is not what a real
site would take. A discarded page kept its `sessionStorage` and its history
and lost its script state, which for these pages is the 60 MB block they
allocate again on load.

An earlier candidate run stamped every page as first seen at the first sweep,
so which pages counted as recent was arbitrary among them: four of the eight
were discarded and four frozen, at 628 MB. A page's idle time now starts from
when a window last wanted it, and the run above is after that change. The
same earlier run happened to have its window covered from the third minute
on, and its discarded pages still loaded when selected, through `activate()`.

The first attempt at the candidate did nothing for a different reason: the
thresholds given as launch arguments arrive as strings and were read as
numbers only. That run became the middle column. The reader now takes both.

### Engine completeness

Run on 2026-12-27 against this branch's Core on a private build of the
pinned engine. Three kinds of evidence are kept apart: the debug-only probe
asked the coordinator and wrote its answers, the page's own state came from
the page and the local server's log, and every pointer, key and script step
in a page was a tool call of the Chrome DevTools MCP attached to the copy's
debugging port. Attaching it puts a debugger on every page, so each discard
below was asked with the MCP stopped, apart from the rows about a debugger.

| Page in the background | Requests in flight | Discard |
| --- | --- | --- |
| A fetch whose response is delayed | 1 until the response, then 0 | `refused: pendingWork`, then `done` |
| A fetch reading a body that drips | 1 until the body ends | The same |
| A fetch aborted | 0 at once | `done` |
| A fetch whose body is never read | 1, also after a forced collection. 0 after `body.cancel()` | `refused: pendingWork` |
| `XMLHttpRequest`, an image, a `POST`, a beacon | 1, then 0 | — |
| A dedicated worker's fetch, and the worker terminated | 1, then 0 | — |
| An event stream | 1 until closed | `refused: pendingWork` |
| A same-origin and a cross-site subframe each fetching | 2, 1, 0 as they end | — |
| A renderer that does not answer | None after 2000 ms | `unknown` |
| Text typed into a form through the MCP | 0 | `refused: unsavedInput` |
| The same form untouched | 0 | `done` |
| A debugger attached | — | `refused: devTools`. A freeze: `refused: recentlyVisible, devTools` |
| Ody's developer tools open on it | — | `refused: devTools`, `done` after they close |
| The anchor of a Peek opened with ⇧-Enter on a link | — | App `refused: presented`. The Peek's page stays active |
| Shown in a second window that is not key | — | App `refused: presented` |
| The History page | 0 | `done`, loaded again when selected |

A discarded page loaded again when its tab was selected, with a second
request at the server.

The races were run by holding the renderer's answer back and acting before
it arrived, with the probe confirming the question was still out:

| While the count was out | Discard |
| --- | --- |
| Nothing | `done` |
| The tab was selected | `unknown`, page active |
| The page navigated | `unknown` |
| The asking task was cancelled | `unknown` |
| The tab was closed | `unknown` |
| The tab was torn off into a new window | `unknown`, page active in the new window |

A sweep dated one day ahead, with the policy enabled for that sweep only,
discarded nothing that was held: the typed form, the event stream and the
Peek's anchor stayed active.

On the stub: a `fetching.` host answers one request and is refused, a
`silent.` host gives no answer and is `unknown`, and a plain page is
discarded.

Media, capture and connection holds were not run again. Brief 43 has them.

### After review

The first review found that a stub page discarded and then loaded in the
background still reported `.discarded`, and that `wantedAt` kept a stamp for a
content whose creation was cancelled or failed. Both were reproduced with the
probe before the fixes and rerun after them:

| Step | Before | After |
| --- | --- | --- |
| Stub: discard a background page, load an address in it without showing it | `.discarded` after the load finished | `.active`, as the live engine already answered |
| Start a page creation and cancel it, three times | One more stamp without an index entry each time | No stamp without an entry, on the stub and on the live engine |

The earlier stub scenarios and the live recovery run were repeated on the
fixed tree with the same results.

A follow-up in the same review found that `ensure` stamped an existing entry
before it checked that the asking window accepts the content's context, so a
request it then answered `.unavailable` still counted as a want and released
the freeze vote. The probe asked for a regular window's frozen background page
from an Incognito window, then from a second regular window:

| Step | Before | After |
| --- | --- | --- |
| `ensure` from an Incognito window, answered `.unavailable` | Stamp renewed, vote released, page active again | Stamp and vote unchanged, page still frozen |
| `ensure` from a second regular window, answered `.moved` | Stamp renewed, vote released | The same |

Both rows read the same on the stub and on the live engine, where the page
had been hidden for five minutes and was frozen by its vote before the two
requests. The earlier stub scenarios were repeated with the same results. A
handoff that goes ahead still counts as a want, the one at a window close
included.

### Post-migration follow-ups

Run on 2026-12-28 on two private builds of the pinned engine in renamed
scratch copies: one with `main`'s Core at `e5486d37`, called before, and one
with this branch's, called after. The policy was enabled by launch arguments
with short thresholds. Every page step was a tool call of the Chrome
DevTools MCP, and nothing else drove the copies. It was stopped before each
wait, as its debugger holds every page. What happened is read from two
places only: the test pages' beacons and socket traffic in the local
server's log, and a page of a test extension that polled `chrome.tabs` for
each tab's `discarded` and `frozen` and reported the changes. The
coordinator's answers were not read, as no probe was used, so a page that
stayed is known to have stayed and not which block kept it.

Discard after 25 s idle, no freeze:

| Background page | Before | After |
| --- | --- | --- |
| Plain | Discarded | Discarded |
| An open WebSocket | **Discarded.** The server saw the socket close after 29 pings | Kept. 250 pings answered to the end of the run |
| A WebSocket opened and closed | Discarded | Kept |
| A WebSocket page that then loaded a new document | Kept in that run, which was not explained. It froze in the freeze run | Discarded |
| A WebSocket page after a same-document navigation | Discarded | Kept |
| A WebSocket in a cross-site subframe | Discarded | Kept |
| A WebSocket in a dedicated worker | Discarded | Kept |
| Connected to a shared worker that fetches | **Discarded** | Kept |
| A WebTransport session asked for and refused by the network | Discarded | Kept |
| Controlled by a service worker | Discarded | Discarded |
| A fetch that never completes, an event stream | Kept | Kept |
| A `beforeunload` handler | Kept | Kept |
| Text typed through the MCP | Not run | Kept |
| Playing audio | Not run | Kept |
| Pages that poll | Twelve that fetch again with no pause: two discarded in six minutes | Four that pause 30 ms: all discarded, each with its last request completed |
| Shown | Kept | Kept |

Freeze after 10 s idle:

| Background page | Before | After |
| --- | --- | --- |
| Plain, a service worker's page, a fresh document after a socket | Frozen | Frozen |
| An open or closed WebSocket, in the page, a subframe or a worker | **Frozen** | Not frozen |
| Connected to a shared worker | **Frozen** | Not frozen |
| A fetch that never completes, an event stream | **Frozen** | Not frozen |
| A page that fetches again 10 or 30 ms after each response | Frozen | Frozen between two requests, or at the retry |

Freeze after 10 s, then discard after 80 s:

| Frozen page | Before | After |
| --- | --- | --- |
| Plain, a service worker's page, a fresh document after a socket, a page that polls | **Never discarded**, to the end of the run at 197 s | Thawed for about 100 ms and discarded in the same attempt |
| A page with a `beforeunload` handler | Never discarded, frozen throughout | At each attempt thawed for about 100 ms, refused and frozen again |

What the runs do not show:

- **The request-start race was not reproduced.** No request was cut by a
  discard on either build, in pages that started one every 20 to 50 ms. The
  one aborted request in the logs is from stopping the before copy at the
  end of its run. That the hold closes the gap is read from the source: the
  count and the hold share a lock, and a deferred request has not left the
  renderer.
- **Why a frozen renderer gives no count** was not traced. The remedy was
  chosen from the runs: asking after the thaw discards at the first attempt,
  asking before it never did.
- A foreground page's requests arrived without a gap over 0.31 s while its
  neighbours were asked, held and discarded.
- Capture did not start under the MCP, as `getUserMedia` waited on Ody's
  prompt. A Peek's anchor, a second window, a debugger and a restore after
  quit were not run again. Brief 43 and the engine completeness run have
  them, on the count as it was, and none of their paths changed here.
- A document from the back-forward cache, a shared worker's own socket and a
  WebTransport session that connects were not run. The local server speaks
  no HTTP/3.
- A trap worth knowing: thirteen pages polling one host starved Chromium's
  six connections for that host and stalled every page for minutes, on both
  builds. The polling pages moved to a second host name.

The stub was built and not driven: it has no debugging port.

After the first review the same run was repeated on a build with its fixes:

| Frozen page, at its discard | Result |
| --- | --- |
| Plain, a service worker's page, a fresh document after a socket | Thawed and discarded in one attempt, as before |
| A poll that had a request in flight at the count | Left awake, frozen again by the policy one sweep later, and discarded at a later attempt |
| A poll with a `beforeunload` handler | Refused at each attempt. Given its vote back at once when the count was zero, and by the policy one sweep later when it was not |

Three of the review's cases were fixed by reading and not staged: a window
that wants the content and lets go of it during the thaw, the policy turned
off while a freeze waits on its count, and the vote that followed a busy
count. The first two need an interleaving within a fraction of a second,
which no step of the MCP can place.

### Memory Saver controls

Run on 2026-12-28. No Chromium build was made. The live engine was the
build of the pinned engine that the engine completeness run left, with that
branch's Core: it lacks the request hold, the socket and shared worker rules
and the delegate method added after it, none of which this change touches.
The app side was this branch, assembled against it into a renamed scratch
copy with its own data directory, its own preferences domain and the mock
keychain.

**The rules, without an engine.** A temporary executable target linked
`OdyApplication` and drove `BackgroundOptimizer`, `WindowCoordinator`,
`KeptSites` and `KeptHosts` with a scripted engine and dated sweeps. It was
never committed. About eighty checks passed:

| Area | Checked |
| --- | --- |
| Host matching | The table [above](#sites-kept-active), typed entries with a scheme, port, path, `*.`, upper case and a trailing dot, and refusals of text that is no host |
| The clock | Counts only in use. A gap of eight hours it was not told of counts as ten minutes. A wall clock set back adds nothing |
| Thresholds | A vote at 30 minutes of use, a discard at 4 hours of use. 23 hours in the background gives neither, 24 hours gives the fallback discard, which still keeps the most recent pages |
| Shown pages | A presented page is never asked. A page shown through a 30 hour sleep is not aged |
| Kept sites | Never asked to vote or discard. Adding a site thaws its frozen pages in the same turn and only in that profile. Removing a subdomain’s exemption removes the covering entry. A page is kept from the sweep after it navigates onto a site and is ordinary after it navigates off |
| Private windows | A choice is held in memory and is never in the file. It ends with the session. A private window cannot remove a profile's entry. A reload of the list reads what was saved, and deleting a profile removes its list |
| Races | A site added while a discard waits on its count stops the discard and notes nothing. The switch turned off during a count gives no discard and releases every vote. On again restarts idle time. A vote cast after the turn-off is released |

**On the live engine.** Every page step was a tool call of the Chrome
DevTools MCP, which was stopped before each wait as its debugger holds every
page. Tabs were opened in the background of the copy's window through a
test extension's `chrome.tabs.create`. What happened is read from the test
pages' beacons in the local server's log and from the same extension's poll
of each tab's `discarded` and `frozen`. The switch was changed by writing
`optimizerEnabled` in the copy's own preferences domain while it ran, which
is the same key-value observation the Settings switch triggers. The copy was
launched in the background with a sweep every 5 s, a vote after 20 s of use,
a discard after 60 s of use, a fallback after 120 s and no recent pages
kept.

| Step | Seen |
| --- | --- |
| Five background tabs, `kept.localhost` on the profile's list, the copy never the active application | Nothing at 20 s or 60 s. At 122 s the four unlisted tabs were discarded together, by the fallback. `kept.localhost` stayed, not frozen and not discarded. `sub.kept.localhost` was discarded, as `.localhost` has no registrable domain |
| `optimizerEnabled` written off while running | The discarded tabs stayed discarded, for 45 s in one run, until the tool attached and loaded them. Loaded again, they were left alone for the 160 s the switch stayed off, past the 120 s that had discarded them before |
| `optimizerEnabled` written on while running | The same tabs were discarded 123 s later, so their idle time began when the switch went on. `kept.localhost` stayed to the end. The file was unchanged |
| A real suffix: `rig-kept.com` on the list, with `sub.rig-kept.com` and `notrig-kept.com`, each mapped to the local server by a resolver rule | `rig-kept.com` and `sub.rig-kept.com` stayed. `notrig-kept.com` was discarded with the plain tab |
| The same run, after the copy became the active application for a time through no step of the run (another scratch copy of Ody was being launched on the same Mac) | The two unlisted tabs were frozen 78 s after they were made, where a run that was never active froze nothing, then thawed and discarded at 126 s. The two listed tabs were not frozen |

An earlier build pruned the list at launch against the engine's profiles.
On a new data directory the engine had not listed the profile yet, the file
was emptied and the listed tabs were discarded with the others. The prune
was removed, and the runs above are after that.

**Chromium's own Memory Saver**, in the same copy:

| Step | Seen |
| --- | --- |
| A new data directory | Neither Local State nor the profile's preferences holds `performance_tuning`. Chromium's Memory Saver is off |
| `chrome://settings/performance` opened in a background tab | It loads, titled "Settings - Performance". The MCP refuses `chrome:` pages, so nothing on it was pressed |
| Local State seeded with `high_efficiency_mode.state` 2 and `aggressiveness` 2, and the profile's preferences with `other.localhost` in `exceptions_with_time`, then launched | Both were read back unchanged after launch |
| Ody's policy on, `other.localhost` in the background | Not frozen and not discarded while the plain tab beside it was both. Chromium's list stops Ody's requests |
| Ody's switch written off 160 s after the tabs were made, then six background tabs left alone with the tool detached | Four tabs were discarded together 7200 s after they were made, and a fifth, made later, 7201 s after it was. Among them `rig-kept.com` and `sub.rig-kept.com`, which Ody's list keeps. `other.localhost`, on Chromium's list, was never discarded. Ody's switch was off throughout, and the Mac did not sleep |

So Chromium's timer did run on Ody's pages once its switch was on, and it
asked neither Ody's switch nor Ody's list. Two of those tabs had been
discarded by Ody and loaded again in between, and still went at two hours
from when they were first hidden: Chromium's timer follows the tab, not the
document. Patch 0060 came of this run, and
[the same run after it](#chromiums-timer-off) discarded nothing.

The MCP attaching loads every discarded tab again. Seen twice: tabs that
had stayed discarded, for 45 s after the switch went off in one run, loaded
in the second the tool attached. A run that attaches it after a discard starts
that page's idle time again.

**By hand**, as no native control was pressed. The Settings section and the
Site Controls row were built, and were not opened in a run. The steps were
written when the switch was off by default and the section was in General.
On an install with no saved choice it now starts on, so turn it off first:

1. Open Settings ▸ Advanced. Under Performance, Memory Saver is off, and the
   list below it is dimmed. The info button says what it does.
2. Turn it on. The list is enabled. Type `Example.com/path` and press
   Return: the row reads `example.com`. Type `not a site`: the caption asks
   for an address and nothing is added. Remove the row with its button.
   With VoiceOver the button reads "Remove example.com" and the field names
   the profile.
3. With two profiles, the row has a profile picker and the caption says
   each profile has its own list. A site added under one profile is
   not listed under the other.
4. Open Site Controls on a site with no exception. Memory Saver reads On.
   Press it and check that it reads Off and the site appears in Settings
   under that tab's profile. Press it again to restore On and remove the entry.
5. Turn Memory Saver off in Settings. The Site Controls row reads Off and
   is dimmed. Its tooltip says Memory Saver is off. Turn it back on in Settings.
6. In an Incognito window on a site the profile keeps, the row reads Off and
   is dimmed. On another site, turn Memory Saver off in Site Controls. Close
   every Incognito window and open one again. The row now reads On for that
   site and `MemorySaverSites.json` never held it.
7. With Memory Saver on, leave a tab in the background while using Ody for
   half an hour. It freezes: a page that counts in its title stops. Select
   it and it runs on. Lock the screen for half an hour instead and it does
   not freeze.
8. Quit and relaunch: the switch and the list are as they were left.

### Site field focus

Run on 2026-12-29 in renamed copies on the stub and on the live engine,
each with its own data directory. A temporary probe, never committed, sent
AppKit mouse and key events inside the copy and wrote the Settings window's
first responder after each one.

| Step | Result |
| --- | --- |
| First open, close and reopen, return from Advanced | Nothing has the keyboard |
| Next key view | The site field |
| Click in the field, then type | Editing starts and the text is there |
| Escape while editing | Editing ends and the text stays. With nothing focused Escape does nothing, and Settings stays open |
| Click in the pane's margin while editing | Editing ends and the text stays |
| Click Add Site with text in the field | The site is saved once and the field is cleared |
| Return | The site is saved and the field keeps the keyboard |
| Settings brought forward while editing | The edit goes on |
| Shortcuts, from an edit in General | Its search field has the keyboard, and Escape or a click in the margin leaves it there |

Two steps need the copy in front and ran on the stub only: the Tab key
reached the field, and clicks at five points in twelve characters put the
caret at 0, 1, 3, 8 and 12.

Not exercised: a physical keyboard and mouse, an input method, and a click
that brings a background Settings window forward. Marked text that the
probe set, with no input method behind it, did not hold Escape back.

These results cover the field in General. It moved to Advanced on
2026-12-31. Focus, click-through and keyboard navigation have not been
verified there.

### Chromium's timer off

Run on 2026-12-28, for patches 0060 and 0061. It repeats the two-hour run
of [Memory Saver controls](#memory-saver-controls) with the same seeded
data, on an engine that has the patches.

**The engine.** The main checkout's build of Chromium 159.0.8154.113 at
`main` c64ea294, with the two patches applied as working changes and built
there: one C++ file, the settings bundle and the framework link, 28 s. The
built app was copied out, the changes were taken back and the output was
built again. Its framework and every resource pack then hashed as they had
before, so the shared build is `main`'s again. The patch branch was not
moved. The app side is this branch, which changes no Swift.

**The copy.** A renamed copy with its own bundle identifier, data
directory, preferences domain and the mock keychain, launched in the
background. It was not the default browser, and the Mac's handlers for
`http`, `https` and HTML files were the same after the run as before. Every
step on a page was a call of the Chrome DevTools MCP's command line to a
test extension's worker, and the tool was stopped before each wait. What
happened is read from the pages' beacons and from the extension's poll of
every tab once a second. The poll also posted a count of all tabs every
30 s, so a quiet stretch of the log is a watched one, and a shell loop
wrote the time every 30 s to show the Mac did not sleep.

**The data**, written while the copy was not running: Local State with
`high_efficiency_mode.state` 2 and `aggressiveness` 2, which is Chromium's
Memory Saver on at its shortest timer of two hours, the profile's
preferences with `other.localhost` in `exceptions_with_time`, and
`MemorySaverSites.json` with `rig-kept.com`. The copy ran with a sweep
every 5 s, a vote after 20 s of use, a discard after 60 s of use, a
fallback after 120 s and no recent pages kept. `rig-kept.com`,
`sub.rig-kept.com` and `notrig-kept.com` were mapped to the local server by
a resolver rule.

**The run.** Times are from the moment the tabs were hidden, read from the
server's log. "Before" is the earlier run on the unpatched engine.

| Step | Before the patch | After it |
| --- | --- | --- |
| Five background tabs with Ody's policy on: a plain one, `other.localhost`, `rig-kept.com`, `sub.rig-kept.com` and `notrig-kept.com` | The plain tab and `notrig-kept.com` discarded at 126.6 s. The other three stayed | The plain tab and `notrig-kept.com` frozen at 25.9 s and discarded at 122.9 s. The other three neither frozen nor discarded |
| Ody's switch written off | At 161.5 s | At 161.7 s. Nothing was frozen or discarded from then on |
| The tool attached, which loads the two discarded tabs again, a sixth tab `plain.localhost/c2` made, the tool detached | At 209.2 s | At 208.2 s |
| Left alone past two hours | `rig-kept.com`, `sub.rig-kept.com`, `notrig-kept.com` and the plain tab discarded together at 7200.7 s | None discarded. The last count before the tool came back, at 8015.0 s, read eight tabs, none discarded and none frozen |
| The sixth tab | Discarded 7200.5 s after it was made | Not discarded 7806.8 s after it was made |
| `other.localhost`, on Chromium's list | Never discarded | Never discarded |

So five of six tabs went at Chromium's two hours before the patch, the two
on Ody's list among them, and none of six after it. The log holds 269
counts from the observer, never more than 30.2 s apart, and 268 times from
the shell loop, never more than 31 s apart: the tabs were watched
throughout and the Mac did not sleep. No page sent a second load in the
wait, which a tab discarded and loaded again would have.

After the wait, in the same copy:

| Step | Seen |
| --- | --- |
| The tool attached and every tab read through the extension | All eight loaded: `discarded` false, `frozen` false, `autoDiscardable` true, none pinned. Attaching loaded nothing again, as nothing had been discarded |
| An extension's `chrome.tabs.discard` on the sixth tab, called 12 s after the tool detached | The tab was discarded |
| Ody's switch written on again, with the copy the active application | The plain tab and `notrig-kept.com` frozen about 22 s and discarded about 63 s after the switch. `rig-kept.com`, `sub.rig-kept.com` and `other.localhost` neither |
| The copy quit and its data read | Local State still holds `state` 2 and `aggressiveness` 2, the profile's preferences still hold `other.localhost`, and `MemorySaverSites.json` is as written |

The copy was launched in the background and still became the active
application through no step of the run: another scratch copy of Ody, run
from another worktree, took the front and gave it up. A log of the
frontmost application, started 99 s in, shows the copy in front from then
to the end, and the freeze in the first row, which needs use, shows it was
in front for a time before that. The earlier run was never in front and
froze nothing. Chromium's timer counts from when a tab is hidden, whichever
application is in front.

**The settings page**, in a second renamed copy on new data, launched with
`--extensions-on-chrome-urls` so that a test extension could read the page
the MCP hides. `chrome://settings/performance` was opened in a background
tab and its elements read by a script the extension ran in it, called
through the MCP:

| Read | Seen |
| --- | --- |
| Sections | General, Power, Speed. No Memory section |
| Switches | The performance alerts, the inactive tab ring, Battery Saver and preloading. None for `high_efficiency_mode.state` |
| "Always keep these sites active" | Shown, with its Add button and "No sites added" |
| The built resource pack against `main`'s | The page's template has no `settings-memory-page` in the patched build and one in `main`'s. Both have the exception list |

**The stub.** It has no engine and the patches do not reach it. A renamed
copy of the stub app from this branch was launched on new data, was still
running after 15 s and was stopped from outside. Nothing in it was read, as
the MCP cannot attach to it.

**Not run:**

- A pressure discard, the discard of a growing frozen page and the Battery
  Saver freeze were not provoked. That they are untouched is from the
  source: each is its own policy object, and the patch changes none.
- The stored switch was not changed while the copy ran. Its change is
  answered by the same function as startup.
- The policy's state was not read from the engine. That it is off is from
  the source and from the two hours.
- Nothing on the settings page was pressed, and no site was added to
  Chromium's list through it. The list was seeded in the file.
- The links on `chrome://discards` were not pressed, and no enterprise
  policy was set.
- `out/Official` was not built. The run is one run, on one Mac, with a
  development build and synthetic pages.

### The default

Run on 2026-12-28, for the change that turns Memory Saver on when nothing
is stored. No Chromium build was made: the engine was the patched build of
[Chromium's timer off](#chromiums-timer-off), and the copy was that run's
bundle with this change's executable put in place of the older one. Core's
header had not changed in between. The copy had its own bundle identifier,
so a preferences domain that did not exist before its first launch, new
data with `rig-kept.com` in `MemorySaverSites.json`, the mock keychain, and
the short thresholds of the runs above. It was launched in the background
without `-optimizerEnabled`. Tabs were made through the Chrome DevTools MCP
and the test extension, with the tool stopped before each wait, and the
stored value was read with `defaults read` on the copy's own domain. Four
background tabs each time: a plain one, `rig-kept.com`, `sub.rig-kept.com`
and `notrig-kept.com`.

| Launch | Stored before | Seen in 150 s | Stored after |
| --- | --- | --- | --- |
| 1 | Nothing: the domain did not exist | The plain tab and `notrig-kept.com` discarded at 124.7 s. `rig-kept.com` and `sub.rig-kept.com` neither frozen nor discarded | Nothing, read while it still ran: no `optimizerEnabled` in the domain |
| 1, continued | Off written while it ran, as the switch writes it | Nothing more in 158 s. The two discarded tabs stayed discarded | Off |
| 2, the same data | Off | None of four new tabs frozen or discarded in 151 s | Off |
| 3, the same data | On, written while the copy was not running | The plain tab and `notrig-kept.com` discarded at 124.1 s. The two kept tabs neither | On |

The continuation of launch 1 shows little by itself, as the tabs that could
have been discarded already were. Launch 2 is the check that off holds.

So with nothing stored the policy runs from launch, a stored off holds over
a restart, a stored on runs, the site list protects its apex and subdomain
in both, and no launch wrote the preference. A renamed stub copy of the
same build was launched on new data and stopped after 15 s, and its domain
held no `optimizerEnabled` either.

**Not run:**

- Settings and Site Controls were not opened, as no native control can be
  pressed or read under the rule above. That the switch shows on, that the
  list and the per-site row are enabled with nothing stored, and
  that the switch stores off when pressed are from the source: both views
  read the same key with the same default as the runtime.
- An upgrade was not staged with an older build. Its two cases are the
  stored states above: nothing stored, and off stored.
- The default thresholds, 30 minutes and 4 hours of use, were not waited
  for. They are unchanged.

**By hand:**

1. With a new data directory and no saved choice, open Settings ▸ Advanced.
   Memory Saver is on and the list below it is enabled. Site Controls on a
   site without an exception shows Memory Saver On.
2. Turn Memory Saver off, quit and open Ody again: it is off, and the list
   and the row are dimmed.
3. Turn it on, quit and open again: it is on.

## On by default

Memory Saver is on unless the user turned it off. That is the author's
decision of 2026-12-28, taken in the change that turned
[Chromium's own timer off](#chromiums-timer-off). With that timer off,
Ody's policy is the only one that frees a background tab before memory runs
short. Until then it shipped off, and this section keeps the reasons as
they stood.

Brief 44 allows enabling the policy only after live evidence verifies recovery
and eligibility. Recovery is verified. The three places where eligibility was
not are now seen on the live engine:

1. **Typed input.** Text typed through the Chrome DevTools MCP into a form
   of a background page refused its discard with `unsavedInput`.
2. **A request in flight.** The page is asked and refused.
3. **Peeks.** The anchor of an open Peek was refused as `presented`.

The follow-ups of 2026-12-28 closed two of the four reasons it stayed off:

1. **A request in the gap.** A zero is now held until the discard, by source.
   The race itself was not reproduced, before or after.
2. **Work that was not counted.** A socket and a shared worker now keep their
   page, seen on the live engine.

They also found that the policy as merged could not discard a page it had
frozen, which is every page it reaches at the default thresholds. That is
fixed and seen.

Since 2026-12-28 it is a setting, Memory Saver in Settings ▸ Advanced
(General until 2026-12-31), with a list of sites to leave alone. It stayed
off by default at first, for what was left, and none of the four has been
closed since:

1. **Typed input was sent by a debugging client**, not by the keyboard. The
   engine's signal is the same for both by source, and no native key was
   used to confirm it.
2. **The thresholds are Arc's and untuned**, and the memory numbers are one
   run on one machine.
3. **The answers were not read in the last runs.** They show what was frozen
   and discarded, from outside. A run by hand with the policy on, in daily
   use, has not happened.
4. **The socket rule is wide.** A page that ever opened a socket is never
   frozen or discarded until it loads a new document. On a profile full of
   pages that keep a socket the policy does little, and the memory numbers
   above came from pages that open none.

Turning it on by default was the author's decision. The recommendation
before it was to keep the default off and to turn the switch on in the
author's own profile first, for a few days of ordinary use. What that would
show and these runs cannot is a real site that loses something no rule here
sees: a draft kept in script alone, or work a service worker does for a
page that is gone. That is still not known, and the four points above are
the default's open risks.

So `OptimizerSettings.isEnabledByDefault` is `true`. `EngineOptimizer`
starts its timer at launch unless `optimizerEnabled` is stored as off, and
in an install that turned it off no freeze vote or discard is ever
requested. [Memory Saver](#memory-saver) has what an upgrade gets.
The recovery fixes are always on, because Chromium's pressure handling can
discard a page with or without the policy.

## Limits

- No native pointer or key event was sent. Page input came from the Chrome
  DevTools MCP attached to the copy's debugging port, which dispatches it
  inside the engine. A granted notification permission was not exercised:
  its block is mapped from Chromium's reason and was not seen live.
- The request count leaves out the requests of a service worker. A response
  left unread, a socket opened once and a shared worker each keep their page
  from being frozen or discarded for as long as the document lives, as
  [above](#sockets-and-shared-workers). A socket a shared or service worker
  opens is seen by nothing.
- A page the policy asked and did not discard starts the requests it tried
  meanwhile up to three seconds late.
- A frozen page that is busy when thawed stays awake until the next sweep
  votes for it again.
- A frozen page is awake for a moment at each discard attempt, every
  `retryAfter`.
- A discard loses what only the renderer held. A page that keeps a draft in
  script without a form field, an edit or a `beforeunload` handler has nothing
  the engine can see.
- A Peek's own page is outside the content index and gets no request.
- Chromium's pressure discards and its discard of a growing frozen page were
  not provoked.
- What a frozen page with timers, a dedicated worker or a service worker
  misses was not studied. A page between two requests of a poll is frozen.
- Idle time has the resolution of one sweep and restarts at launch: a page
  restored at launch counts as wanted then.
- The thresholds are Arc's and Dia's and untuned. `keptRecent` counts pages
  in every window and profile together.
- Whether the Mac is in use is read from notifications. One that never
  arrives leaves the clock running or stopped until the next one, and a
  running clock is bounded only by the two-interval step. The lock and
  screen saver notices have no public constant. None of them was provoked
  in a run: the clock's rules were checked with dated sweeps, and on the
  live engine only active against not active was seen.
- Use is the whole application's. A window on another desktop, or one
  covered by another of Ody's windows, counts as in use while Ody is the
  active application.
- A site kept active is exempt from Ody's policy only. Chromium still
  discards it under memory pressure and freezes it under Battery Saver.
- A page already discarded when its site is added stays discarded until it
  is shown.
- The list matches hosts, not paths or ports, and an internationalized name
  must be typed in its `xn--` form.
- Chromium's own Memory Saver is off in the engine and its stored switch is
  left as it is. Its exception list is untouched and can be changed on
  `chrome://settings/performance`, as [above](#chromiums-own-memory-saver).
- The Settings section and the Site Controls row were not opened in a run.
  The steps [by hand](#memory-saver-controls) cover them.
- Measurements are from one machine, one run each, on synthetic pages that
  hold a fixed block of memory.

## Temporary code

None. The probe and the switch that turned the reload off for the before and
after runs existed only in scratch builds. The
[cleanup checklist](../../decisions/migration/cleanup/README.md#phase-8--engine-optimizer)
has the searches.

Related: [Window and page runtime](../window-runtime/README.md) · [Engine stub decisions](../engine-stub/README.md) · [Store-backed application and windows](../store-shell/README.md#closed-window-scopes).

Return to the [feature inventory](../README.md).
