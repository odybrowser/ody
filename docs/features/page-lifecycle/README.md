# Page lifecycle and background optimizer

**Proactive optimization ships disabled.** [EngineOptimizer][optimizer]
starts its timer only when enabled. Lifecycle reporting and recovery
from an engine discard work independently of the timer.

[optimizer]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Optimizer/macOS/EngineOptimizer.swift

A background page can be frozen or discarded by the engine while its Ody page
stays. The app says which pages it no longer wants and for how long. The
engine says whether touching one is safe, does it, and reports what actually
happened. See [why the policy is off](#the-decision-to-ship-it-disabled)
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
| `ui/Sources/Ody/Features/Optimizer` | `OdyApplication` | `OptimizerSettings`, `BackgroundPolicy` and `BackgroundOptimizer`. |
| `ui/Sources/Ody/Features/Optimizer/macOS` | `Ody` | `EngineOptimizer`, which reads the preferences and runs the sweeps. |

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
runs one sweep at a time, and before each action checks that the policy is
still enabled and that the page was not wanted since the sweep began.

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
| `isEnabled` | `false` | `optimizerEnabled` | Ody's own |
| `interval` | 300 s | `optimizerInterval` | Arc's optimizer tick |
| `freezeAfter` | 30 min | `optimizerFreezeAfter` | Arc |
| `discardAfter` | 4 h | `optimizerDiscardAfter` | Arc |
| `keptRecent` | 10 | `optimizerKeptRecent` | Arc keeps its ten most recent tabs from a discard |
| `retryAfter` | 15 min | `optimizerRetryAfter` | Ody's own |

The Arc values are from a static read of its optimizer. They were not tuned
against Ody and are development overrides only: no setting shows them. The
preferences are read once at launch.

- A page's idle time starts when it was last presented or last wanted by a
  window, to the resolution of one sweep.
- A presented page and a discarded page get no action.
- A page idle for `discardAfter` that is not among the `keptRecent` most
  recently used is asked to discard.
- Otherwise a page idle for `freezeAfter` without a vote is asked to vote.
- A discard and a freeze vote are noted apart. A page whose discard waits
  and that holds no vote is asked to vote, so a page thawed for a discard
  that found it busy does not stay awake until the next attempt.
- A request whose last answer was not `done` waits `retryAfter` before it is
  asked again.
- Turning the policy off releases every vote. A request that was waiting on
  a count when it was turned off ends the sweep, and a vote it cast is
  released.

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

## The decision to ship it disabled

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

It stays disabled, for what is left:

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

Enabling it is the author's decision. The recommendation is to keep it off
in a release and to turn it on in the author's own profile first, with
`-optimizerEnabled YES`, for a few days of ordinary use. What that would show
and these runs cannot is a real site that loses something no rule here sees:
a draft kept in script alone, or work a service worker does for a page that
is gone.

So `OptimizerSettings.isEnabled` is `false`, `EngineOptimizer.start()` returns
at once, and no freeze vote or discard is ever requested in a default build.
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
- The thresholds are Arc's and untuned. `keptRecent` counts pages in every
  window and profile together.
- Measurements are from one machine, one run each, on synthetic pages that
  hold a fixed block of memory.

## Temporary code

None. The probe and the switch that turned the reload off for the before and
after runs existed only in scratch builds. The
[cleanup checklist](../../decisions/migration/cleanup/README.md#phase-8--engine-optimizer)
has the searches.

Related: [Window and page runtime](../window-runtime/README.md) · [Engine stub decisions](../engine-stub/README.md) · [Store-backed application and windows](../store-shell/README.md#closed-window-scopes).

Return to the [feature inventory](../README.md).
