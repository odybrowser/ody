# Window and page runtime

[Follow a page between two windows](../../learn/page-ownership/README.mdx),
then use this note for creation, handoff, close and quit behavior.

Both products run on this runtime. Every page is made, bound, moved, closed
and released through one `WindowCoordinator`. A window's
[`WindowScope`](../store-shell/README.md) decides what the window shows, and
the [stores](../tab-model/README.md) are the only writers of the saved state.

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/Ody/Features/Windows` | `OdyApplication` | The coordinator, its content index, a runtime for each window, an owner for each window and context, pending creations, handoffs, closing groups, leave checks, the closed-window record and the snapshot. The [tab owners](#tab-owners) `TabOpening`, `TabSwitching` and `TabClosing`, with `TabPages`. |
| `ui/Sources/Ody/Features/Windows/macOS` | `Ody` | `ODKEngine` and `EnginePage`, the only conformers of `LiveEngine` and `LivePage`. |
| `ui/Sources/Ody/Features/Application` | `OdyApplication` | `QuitCoordinator`. |
| `ui/Sources/Ody/Features/Application/macOS` | `Ody` | `QuitDownloadsPrompt` and `QuitFailurePrompt`. |
| `ui/Sources/Ody/Features/Archive` | `OdyApplication` | `ClosedTabs.record(_:in:named:focused:)`, which files a settled closing group. |
| `ui/Sources/Ody/Features/Application/macOS` | `Ody` | `PageRouting`, which answers the engine about a page by the window that holds it, and `QuitPeekArchive`. |
| `ui/Sources/Ody/Features/Windows/macOS` | `Ody` | `WindowHosting`, a window's `WindowHost`, with `WindowPages`, which answers `TabPages`, and `PageEvents`. |

The portable files name no ODK, AppKit or SwiftUI type. They reach the
engine through `LiveEngine`, a window through `WindowHost` and a window's
pages through `TabPages`.

## Owners

`ApplicationLaunch` makes one `PageRuntime`, a `WindowCoordinator<ODKEngine>`,
before the storage opens. Native window creation and AppKit's restoration
callbacks stay in `ApplicationDelegate` and `BrowserWindowController`. A
`WindowScope` registers its window with the coordinator as it is made, and
its `WindowHosting` is the `WindowHost`.

| State | Its one writer |
| --- | --- |
| Which window holds a content's page, its generation and phase | `WindowCoordinator`, in `ContentIndex` |
| The pages and Peeks a window holds in a context, and that context's engine browser | `WindowContextController`, through the coordinator |
| A window's pages and Peeks as its views read them | `WindowPages`, a projection of the window's runtime |
| What a window shows: selection, Space, panes, placeholders | `WindowSelection` and `WindowPresentation`, in the window's `WindowScope` |
| The saved Spaces, tabs, windows and session links | The stores, written by the [storage](../storage/README.md) |
| Closed-window records | Reported once through `windowClosed`; the [storage](../storage/README.md#closed-windows) keeps them |
| The quit attempt | `QuitCoordinator` |
| A page's freeze vote and a discard | `WindowCoordinator`, asked by `BackgroundOptimizer` only |

A `WindowKind` is regular, standalone, incognito or little, saved with the
window. Only regular windows share pages. A context is a profile and
a mode, so one window has a separate owner, with its own engine browser, for
each profile it shows a Space of, and an incognito window's owner never accepts
a regular context. A [cross-profile tab move](../store-shell/README.md#moves-across-profiles)
recreates the tab and its contents in the destination context. Changing
the profile of an existing Space is disabled.

Ending an owner (`endOwner`) releases each page it still holds, once, while the
owner is still registered, then forgets the owner and stops its browser's
events. Each released page’s consumer ends with its stream.

A page is named by its content: the coordinator's key is the `ContentID`
with the context of the store that holds it.

## Creation

`ensure(_:for:restoring:)` is the one way a page comes to exist for a content.

- With no entry it reserves a generation, records one `PendingCreation` naming
  the maker and the requesters, opens the window's browser in that context and
  asks the engine.
- A second request while the first is pending joins it. The requester becomes
  the holder, as the last window to select a tab takes its page, and no second
  page is asked for.
- A request for a live page held elsewhere is a handoff.

When the engine answers, the result is accepted only if the pending creation
and the index entry still carry the reserved generation and the entry is still
being created. Anything else releases the page through the adapter that made
it. An accepted page goes to the intended holder if that window is open, is not
closing, takes the context and still has the tab; then to a window that
presents the content; then to its maker. A page made in another window is moved
by the engine before it is bound, and one that nobody can take is released.

[WaitingNavigations][waiting] holds at most one pending address per
`ContentID` across windows. A newer request for the same destination
replaces it. If A enters an address and B then enters another, B’s wins
even if A ends up receiving the page. Different panes can have different
requests. The holder decides focus from what it presents when the page
arrives, so a late page can be installed without taking focus.

[waiting]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Navigation/WaitingNavigations.swift

A failed creation clears the reservation and is remembered by generation. The
next request reserves a new one. What happens to the reopen handle a creation
took is under [Reopen handles](#reopen-handles).

## Events

A page gets one consumer when it is first bound, a task over `Page.events` kept
by the coordinator under the page's ID until the stream ends. A handoff changes
the index and leaves the task alone, so no event is read twice or dropped while
the page moves.

The coordinator routes window events to the holder named in the index at
delivery. `PageRouting` installs what cannot wait for a turn. The page’s
`canNavigateExternally` and `navigationPolicy` closures ask the current holder
when the engine calls them. Picture in Picture and a web dialog's close are the
application's and are taken before any window sees them. An event for a page no
window holds is answered so the engine is not left waiting: a "Leave site?" is
accepted and save prompts are declined.

## Handoff

`handOff(_:to:)` moves a live page to a window that accepts its context.

1. A page that is closing, or whose window is asking its pages to leave, is not
   moved, and no page is while a quit asks or holds its approval
   (`isLeavingForQuit`). The request is kept and runs when the close or the
   leave check is cancelled, or the quit returns to browsing. It is dropped
   when the page closes, and when the holding window closes the waiting window
   makes the page anew. While the waiting window is closing itself the request
   stays, and runs when that close is cancelled.
2. The receiver's browser is opened and the entry is marked as transferring.
   The source may keep a frame for its placeholder.
3. `Page.move(toWindow:)` answers. On refusal the entry returns to live, the
   holder, the index and the engine are as before, and the receiver shows a
   placeholder for what it presents.
4. On acceptance the owners and the index change together, then both hosts are
   told. The receiver takes the dialogs, permission requests and extension
   requests the source was presenting for the page.

An address entered in a window whose request is waiting (step 1) is kept as a
`WaitingNavigation` that waits for the handoff. `took` loads it once when the
page arrives, in whichever window receives it, and removes it. A transfer with
nothing waiting loads nothing, so the page keeps its address and history. The
waiting address is dropped when its window stops presenting the tab and when
the engine refuses the move, so a later transfer does not load it. When the
holding window closes instead, the page made anew for the waiting window loads
it.

The engine can also move a tab between two of the app's windows on its own, as
an extension's `chrome.tabs.move` does. Core keeps the tab's `PageImpl`, points
it at the receiving browser, installs its delegate there and reports
`.movedToWindow`. `moved(_:to:)` then does step 4 for a move that already
happened: owners and index change together, and `WindowHost.arrived` runs what
`took` runs. A lone ordinary tab's row goes to the receiving window's list of
the same Space first, since an ordinary tab is in one window's list and the
page is now in the other. Pins and Favorites keep their rows, which every
window of the profile lists. A window of the other browsing mode is not a
receiver. Ody's own: Arc's handling of an extension's move was not traced.

A page whose row cannot follow is given back to the window that lists it, by
the transfer above without a kept frame, so no window holds a page it does
not list: a pane of an ordinary split, whose row holds the other panes too,
and a tab whose store refused the edit. `arrived` answers whether the window
took the page, and `giveBack` runs the return. The row, the split and the
page are left as they were; nothing is closed or made anew.

The return does not need the listing window to present the row, so a
background tab comes back as a shown one does. A return is owed to a window
for as long as it is [home](#a-page-away-from-its-row) to a page held
elsewhere. `awaitsReturn` reads that from the index and the records each
time, and no list of owed returns is kept, so none can outlive a page that
moved or ended or a row that left the window.

| The return | Then |
| --- | --- |
| Happens | The page is back with its row |
| Is deferred, as the receiving window is asking its pages to leave or a quit is | It is kept as a deferred transfer. A window's check runs it before the window is asked again, and a quit runs it when it returns to browsing |
| Is refused by the engine | The listing window shows a placeholder and asks again when the row is selected or the window becomes key, as for any refused transfer. The return stays owed: a close of the listing window is cancelled and tries it once more, as for a deferred one |
| Meets a listing window that is closing | That close is cancelled and the page is returned, as below |

Until the return happens the page is
[away from its row](#a-page-away-from-its-row), which has its own rules.

### A move out of a closing window

The author's decision of 2026-12-28: when an extension moves a tab out of a
window that is closing and the receiving window cannot show it, that close is
cancelled and the page goes back to its window. The window is not closed
again by itself; the next close command asks it whole, the returned page
included.

- **No leave question is running for the window.** `giveBack` cancels the
  close at once with `cancelClose`, which runs the return. The window
  controller's `askToLeave` then answers false, as for a refusal.
- **Its leave question is running.** Nothing moves into a browser that is
  being asked. The return waits, and another page's "Leave site?" on screen
  stays. The moved page's own is answered Stay, as under
  [A page away from its row](#a-page-away-from-its-row). When
  the engine answers, `askToLeave` cancels the close instead of acting on the
  answer: an approval is withdrawn with `cancelLeave(windowIDs:)`, so the
  engine holds none for a close that did not happen, then the page is
  returned and the answer is false. Leave on that prompt therefore does not
  close the window that time.
- **A return was already owed when the window's check begins**, as when it
  was deferred by another window's check or refused by the engine. The check
  cancels the close and `cancelClose` runs each return owed to the window,
  before anything is asked. A window is owed a return only while no other
  window that is staying open lists the page.

It is one attempt for each cancelled close and nothing runs on a timer. A
deferred transfer to a closing window is kept until that close is cancelled,
not spent on an attempt that cannot succeed.

While a quit holds its approval no page moves, so a close cancelled then
leaves its return deferred until the quit ends.

### A page away from its row

A page is away when the window that holds it does not list its content and
another open window does. `home(of:)` names that window: the first that
lists the content and is not closing, else the first that lists it. It is
the state between an engine-made move and its return. It is also what a
transfer the user started leaves when the row moved and the page did not.
Nothing else is away. A tab in a Space the window is not showing is still
listed by it. An archived tab, a closed tab and a tab of a closed window are
listed by no open window, so a page of theirs has no home. The holder
cannot show such a page, as `TabSwitching.reveal` needs a row the window
lists, so it cannot show the page's "Leave site?" either. `PageEvents`
accepts that question from a page that is neither shown nor the front Peek.
Before these rules an away page was answered the same way, so edits in it
could be lost without a prompt when its holder closed or the app quit.

The rules are Ody's own, as Arc's handling of an extension's move was not
traced. They extend the decision above: the user is never asked to choose in
a window that cannot show the page, and the page goes back to its row.

- **Home first.** `sendHome` gives an away page back to the window that lists
  it, by `giveBack`. It runs when the holder's close begins, before the
  holder is asked and before it is asked again, before a quit's first check,
  and whenever a close of the holder, a quit or a close of the page itself is
  cancelled. A return that happens leaves nothing to ask in the wrong window.
- **Never unseen.** An away page's "Leave site?" is answered Stay. The window
  close, the quit or the tab close that asked ends as a refusal does, and
  that cancellation runs the return, so the next attempt asks the page in a
  window that shows the prompt.
- **No prompt left behind.** When a return does not happen at once,
  `WindowHost.stranded` answers Stay to a "Leave site?" already pending for
  the page. Nothing could show it any more, and for a tab's own close the
  return waited for an answer that could not be given.

| An away page meets | Then |
| --- | --- |
| A close of the window that holds it | The page goes home in `beginClose` and the window is asked without it |
| The leave check of that window, having arrived during it | When the engine has answered, its approval is cancelled as for any page that arrived, the page goes home and the window is asked again, whole |
| A quit that begins | The page goes home before the first window is asked |
| A quit that is asking or holds its approval | No page moves during a quit. A page that asks answers Stay: the attempt ends, the approvals given are cancelled as after any refusal and the page goes home. A page that does not ask ends with the app |
| A close of its own tab, from the window that lists it | A page that asks answers Stay: the tab stays, the page goes home and the next close asks it there |
| A return the engine refuses | It stays where it is and stays away, as its home cannot close: that window's check cancels the close and tries the return. Each close or quit the page refuses tries it once more too |
| A close Ody starts without asking, of its holder or its home | `closeUnasked` tries the return first. If the page is still away the window is asked instead, by `performClose`, and the rows above apply |

Nothing runs on a timer: each attempt follows a close, a quit or a
cancellation.

Ody closes some windows without asking, as their pages have ended or left:

| The close | Where |
| --- | --- |
| A standalone, incognito or Little window whose last tab closed | `TabClosing.closeWindow` |
| A standalone or Little window whose tabs were moved to a regular window | `ItemMoves.closeWindow` |
| A Little window that shows no page yet, when it loses key, when its command bar is dismissed or acts, and at Quit | `BrowserWindowController.windowDidResignKey`, `StoreCommandBarHost`, `CommandBarPerforming`, `ApplicationDelegate.quit` |

Each called `NSWindow.close()`, which skips `windowShouldClose`. `beginClose`
tried the return, but `finishClose` followed in the same turn and released
whatever the window still held, so a page whose return was deferred or
refused ended unasked, and a quit that was asking defers every return. All
of them now go through `WindowScope.closeUnasked`. It asks
`mayCloseUnasked`, which sends the window's away pages home and answers
whether the window holds none and is owed none. If so the window closes as
before. If not, `performClose` runs the asked close of
[Closing a window](#closing-a-window): a page that asks answers Stay and the
window stays open, a page that does not ask ends with the window, and a
check that meets a quit waits at the gate until the quit has answered. A
window left open this way may show no tab. Its next close command tries
again. Once the quit has committed, every page has agreed and the windows
close as before.

Only the first two closes have a known way to hold an away page. A Little
window Ody made has a popup browser, and Chromium's tabs API moves a tab
only between normal windows (`kCanOnlyMoveTabsWithinNormalWindowsError`), so
one that shows no page holds none. A window made for a browser the engine
created, as for an extension's `chrome.windows.create`, is a Little window
with a normal browser and can be either end of a move. So can an incognito
window. The closing window lists nothing by then, its rows being closed or
moved, so it is owed no return; the check is made all the same.

Which window is home was checked against the records, after a reviewer of
PR #359 asked whether a third window could be picked. `WindowHost.lists` is
`WindowRecords.space(of:)`, which asks `isShown` for the row's root, and an
ordinary root names its window (`ContainerKey.ordinary(space, window)`). So
an ordinary tab and a pane of an ordinary split are listed by one window, and
that window is home. A pinned or Favorite row is listed by every regular
window. A regular receiver lists it too and takes the page, so such a row
needs a return only from a window with a Space of its own, and then the
first regular window that is not closing is home, which may not be the one
the page left. That window can show the page and its prompt, and the one it
left asks again on selection or on becoming key. A regular window that is
closing while another stays open is therefore not home, and its close goes
on: the page is kept by the other.

What this does not cover, read from the source and not run:

- A refusal on an away page's behalf shows no prompt. The window stays open
  or the quit ends without a word, and the next attempt asks.
- While the engine refuses to move an away page that asks, its holder and
  its home cannot close, its tab cannot be closed and the app cannot quit.
  Each attempt tries the return again, so this lasts as long as the refusal.
  `PageImpl::MoveToWindow` refuses in three cases: the page has no contents
  or no browser, and then it cannot ask; the profile can open no browser for
  the window; or the tab is not in the strip Core believes holds it, which
  the report of the move that put it elsewhere ends. No way to cause a
  refusal that lasts is known. Ending it from the UI would need the prompt
  shown for a page no window shows, or Core naming why it refused.
- A page whose row no open window lists is not away, and its question is
  accepted unseen as before. Ody's own closes no longer lead there: the home
  of an away page cannot close asked or unasked. What is left is a close Ody
  does not start. `windowWillClose` runs `scope.close()` and `finishClose`
  in one turn and AppKit takes no answer there, so a window AppKit closes on
  its own cannot be kept. No such close of a browser window is known while
  Ody runs. An extension's `chrome.windows.remove` is not one: it closes an
  engine browser and no window, as [Closing a window](#closing-a-window) has
  it, and a window whose row has a page away is not one that close can end.
- A page that does not ask ends with the window that holds it when that
  window closes while the return is deferred or refused. Its row stays and
  loads again when shown.
- A window asked again shows a second "Leave site?" for a page of its own
  that had agreed, as under [Limits](#limits).

Each pane of a split is its own content and moves by its own answer. A pane the
engine refuses stays with its holder and the receiver shows a placeholder for
it; the next selection asks for the outstanding pane only. A Peek moves after
the page it is anchored to. When that page is refused the Peek stays too, and a
Peek that was left behind is fetched the next time its anchor is ensured in the
window that holds the page.

## Closing pages

`requestClose(_:in:)` marks the content as closing and asks the engine. A
closing group gathers the requests of one user action and settles once, when
every member has an outcome:

| Outcome | Meaning |
| --- | --- |
| `closed` | The engine confirmed, with a reopen handle when it gave one. |
| `kept` | A "Leave site?" kept the page. The content is live again and a waiting handoff runs. |
| `released` | The page left the index another way while it was closing. |
| `busy` | The page was already closing for another group. This group neither closed nor kept it, and the group that asked first settles it. |

`close(_:in:finish:)` closes several contents as one group and counts a
content without a page as closed, with the [reopen handle](#reopen-handles)
staged for it when there is one. A content whose page is already closing is
`busy`, never closed, so nothing is filed for it before its own "Leave site?"
is answered. `ClosedTabs.record` files the settled result
with the [tab model](../tab-model/README.md#closing-undo-and-reopen): one close
group and one undo step for the tabs that closed whole, with their handles, and
nothing for a group that was cancelled, which is one where no page closed or
was released and at least one was kept or busy. A split that lost only some panes files
each lost pane as its own group, because a close group holds whole tabs or one
pane.

`TabClosing` is the window's caller: ⌘W, a close of several rows and a
closed pane all go through it and react to the `closed` and `closeCancelled`
events.

The `closed` event reaches the holding window before its group settles, so
the window tells the two kinds of close apart with `settlesClose(of:)`:

- **Asked for.** The page belongs to a group with a completion. The window
  only lets go of the page and leaves the records alone; the completion
  archives once, with the whole result. That is what keeps a closed split one
  tab and a Clear one step, gives auto-archive its own reason, and lets
  Delete Space and a move across profiles decide what happens to the tabs.
- **Not asked for.** The page closed itself. Its tab, or its pane of a split,
  is archived at once as a manual close, and nothing is filed with
  `ClosedTabs`, so neither ⌘Z nor ⇧⌘T brings it back, as in Arc. A pinned
  tab's page rests its row and a Favorite's leaves its tile.

Rows of a group stay until its last page answers. A page made again for one
of them in that time is dropped when the group is archived.

## Reopen handles

`stage(_:in:)` keeps the handles of reopened tabs by content and context until
a page is made. `ensure` takes a content's handle when it reserves the
creation and passes it to `LiveEngine.makePage`, so the first window that
wants the content restores it. A content that already has a page or a
creation is staged nothing, and a page bound for a content another way clears
its handle.

| A staged handle | Goes |
| --- | --- |
| Its content's page is made | To the engine, once |
| The engine makes no page | Back to the window that asked, unused |
| Its page arrives after the creation was cancelled | To the engine, which spends it; the page is closed again and the handle of that close goes back to the window that asked |
| Its content is closed without a page | Into that close's `ClosingResult`, as the handle of a closed page |
| A redo takes its tab | Back to `ClosedTabs`, as an answer of `reclose` |
| Its content has no owner left in its context's store | Nowhere: `keepReopenHandles` drops it, on every store change |

`reclose(_:in:closed:)` is the close a redo asks for. It answers the unused
handles at once. A live page that is not already closing is unbound, held
until the engine answers and asked to close, so the reconcile that follows the
redo's commit finds no page to drop, and its handle is reported when the
`closed` event arrives. A close that is cancelled releases the page.

A handle is keyed by `ContextID`, as the engine's closed sessions belong to a
profile, and is never read for another content. A tab moved to another
profile is a new content there and loads its address.

`ensure` takes the handle before the engine answers, and the engine erases a
closed session when it restores it (`TabRestoreServiceHelper::RestoreEntryById`).
So a creation that does not end in a bound page would lose the tab's history.
`abandon` covers the three ways that happens.

- The engine made no page. Core answers nil before it reaches the restore
  (engine not running, profile not loaded, no browser), so the handle is still
  good and is handed back.
- The page arrives restored after its creation was cancelled, or no window can
  take it. The handle is spent. The page is closed through the engine as a
  `reclose`, with no window to show it, and the handle of that close is handed
  back when `closed` arrives. A "Leave site?" from it is accepted like any
  page no window holds.
- The page arrives not restored. It is released as before.

Until the second of these answers, the content has no handle anywhere: the
first is spent and the next does not exist yet. A creation that is cancelled
after it took a handle marks its content as recovering, and a creation
reserved for that content meanwhile makes no page. It waits, and is made with
the recovered handle when the close answers, so reopening a tab twice in quick
succession still restores its history. It is made without one when the close
gives no handle, is cancelled or the page ends first, so a waiting creation
always gets its page.

A handle is handed back through `WindowHost.kept` to the window that asked for
the page. `ClosedTabs.adopt` puts it into the newest close group that holds
the content, so the next ⇧⌘T restores the history, and stages it when the
content is open. With the window gone it is staged directly. This is Ody's own:
Arc's handling of a reopen that is closed before its page exists was not
traced. Closing a tab in the turn it was reopened and reopening it again gave
a page without Back on the stub before, and gives its history now.

## Closing a window

1. `beginClose` marks the window as closing, sends home each page that is
   [away from its row](#a-page-away-from-its-row), and hands
   each page of a regular window to another regular window that is not closing
   and lists the content (`WindowHost.lists`): the one whose placeholder for
   the tab is newest, else the first. Pins and Favorites are listed by every
   regular window, so their pages move. An ordinary tab is in one window's
   list, so its page stays with the closing window, is asked in step 2 and is
   released in step 4. A window that is closing is never a receiver from this
   moment, even inside one turn.
2. `askToLeave` runs through one gate, so two windows are never asked at once
   and a quit's check waits for a window's. It notes the pages the window held
   when its check began. If the window holds another page when the engine
   approves, the approval is cancelled with `cancelLeave(windowIDs:)` and the
   window is asked again, whole, until an approval covers the pages it holds.
   A window that holds what it was asked about is asked once. A page away
   from its row goes home before each ask.
3. A refusal clears the closing mark with `cancelClose`. Pages that left stay
   where they went and waiting handoffs run. A close is cancelled the same
   way, whatever the engine answered, when a page the engine moved out of the
   window has to come back to it: see
   [A move out of a closing window](#a-move-out-of-a-closing-window).
4. On approval `finishClose` cancels the window's pending creations, releases
   what it still holds, closes the engine window once and unregisters the
   window. A regular window leaves a `ClosedWindowRecord`: its shown Space and
   its selection by Space. Standalone, incognito and Little windows leave none, and an incognito close forgets the failed creations of
   private contexts.

A closing window accepts no page through `ensure`, so a tab the user makes
there waits as a row. A page the engine makes is different: a page that one of
the window's pages opens arrives as `.opened`, gets its tab and is bound by
`bind`, closing or not, because dropping it would lose it. The second ask of
step 2 is for that page. It is Ody's own, as Arc's close was not seen with a
page opened during its leave check. Without it the stub released the late page
unasked, and on the live engine its `beforeunload` ran only from Chrome's own
window close, after Ody had closed the window and dropped the page, when no
window was left to show its "Leave site?".

Handing an ordinary tab to a window that does not list it left the page where
no window showed it: the closing window's check no longer asked it, its audio
went on, and its "Leave site?" was later accepted for it as a page no window
presents. On the stub, closing the first of two windows with an asking,
playing ordinary tab closed the window unasked with the page held by the
second; now the first window asks, Stay keeps the page with it and Leave ends
it.

The engine can ask for a close itself, as an extension's
`chrome.windows.remove` does. That call closes one engine browser, which is
the tabs of one profile in one Ody window, and never the Ody window:
`WindowsRemoveFunction` calls `BrowserWindowImpl::Close`, Chromium's
`UnloadController` asks that browser's pages, and the coordinator hears of
nothing but each page's end. A regular window stays open, and when the tab
it showed has ended it selects its next row, which loads in a new browser.
A window with a Space of its own closes when the last content of that Space
has ended, through `closeUnasked`. Browsers of other profiles are not
touched, and the app runs on after its last browser, as Core holds a
keep-alive of its own. The coordinator cannot keep such a close from a page,
so the rules are Core's:

- Core marks the browser as closing. A tab made in it meanwhile is not
  reported, as it would get a row that the close then ends.
- A page that has an owner is reported whatever the mark says.
  `chrome.tabs.move` can put one there, since Chromium refuses a move only
  into a browser whose deletion is scheduled. The coordinator then sends it
  home or leaves it there with its row, as under [Handoff](#handoff).
  Unreported, a pane of a split stayed in the closing browser while its own
  window went on showing it, its "Leave site?" was accepted with no prompt
  and it ended with that browser.
- When a page refuses to leave, Chromium abandons the close, so Core clears
  the mark once the browser's `UnloadController` is no longer attempting it
  and reports every tab the browser holds. A tab made during the close gets
  its page then, and a page that was reported is not reported twice. The
  check runs a turn after `BeforeUnloadFired(false)`: a refusal that is one
  of several pending answers leaves the mark until Chromium has cancelled
  the whole close. Ody's leave check runs the same check on each browser
  before it reads the mark, so one that starts inside that turn asks the
  browser's pages as it asks any other's.
- Ody's own leave check, for a window's close or a quit, is refused when it
  reaches a browser whose close by an extension still has a page to ask
  (`WindowBrowser::AsksToClose`). It used to pass over every marked browser,
  so the window or the app went on while that prompt was up. A mark with no
  question behind it refuses nothing: the test is the mark, a close that is
  queued or that the controller is attempting, and a page it has yet to ask.
- The leave check is also refused when it reaches a browser one of whose
  pages has a "Leave site?" that the check did not raise (`HoldsLeavePrompt`
  in `window_browser.mm`). That is the prompt of an extension's close, of a
  tab's close, of a reload or of a navigation, whether it is on screen or
  waiting its turn behind another page's. Chromium stops counting a page as
  one to ask 500 ms after its `beforeunload` was sent, for as long as its
  prompt is up (`RenderFrameHostImpl::BeforeUnloadTimedOut`). After that
  `TabsNeedBeforeUnloadFired` is false for it, so the test above took a
  closing browser whose only question was on screen for one with none, and
  `RunBeforeUnloadForShutdown` passed such a page over in any browser. The
  quit then committed and the page ended with its prompt unanswered and its
  text. The test reads the dialogs themselves, so it holds from the moment a
  prompt exists and does not wait for that half second. The refusal shows
  nothing. A window asked before that browser has had its question by then,
  as under [Limits](#limits). The prompt stays up, its answer settles only
  the close that raised it, and the next quit or window close asks as usual.
- A close is queued from `BrowserWindowImpl::Close`, which sets the mark,
  until the task it posts hands the close to Chromium's controller
  (`WindowBrowser::OnCloseStarted`). The controller is idle for that turn,
  so a leave check of Ody's that started inside it took the browser for one
  with no question left and went on, and the window's close or the quit
  then ended a page with unsaved text unasked. A queued close refuses the
  leave check as one being attempted does. It lasts one turn of the run
  loop: the next close command or quit meets the close itself. A queued
  close also keeps its mark from the check above, which would else clear the
  mark of a close that follows an abandoned one in the same turn.
- A close by an extension that arrives while Ody's leave check is asking the
  same browser is dropped (`WindowBrowser::AnswersLeaveCheck`). Chromium
  ignores a close while that check runs, so the mark would stand for a close
  that never starts: pages arriving after the answer would go unreported,
  and every later leave check would pass the browser over. The extension's
  call returns as it does for any close.

[An extension's window close](#an-extensions-window-close) says which of
these ran and which were read.

A window that is closed without asking goes through `finishClose` directly,
which runs `beginClose` first. Ody's own such closes start in
`WindowScope.closeUnasked`, which closes the window only when it holds no
page away from its row and is owed none, and asks it otherwise, as
[A page away from its row](#a-page-away-from-its-row) has it.
If it was being asked, for the first time or again, the `LeaveCheck` settles
when the last asked window has closed, so the gate is free for the next close
whatever the engine does with the abandoned question.

The coordinator keeps no list of them. It passes each record to `windowClosed`
as the window ends, and [`ClosedWindows`](../storage/README.md#closed-windows)
saves the window's shown Space and selection when the storage is open. On a
standard launch nothing listens. The record names no pages: a closed window's
tabs are the ones in its ordinary lists, a tab is in one window's list, and so
two windows that closed after handing pages to each other reopen without a
tab appearing twice.

## Quitting

`QuitCoordinator` runs one attempt at a time.

1. `applicationWasAskedToQuit` is passed to the updater, then running downloads
   are asked about. Keeping them ends the attempt.
2. The [storage](../storage/README.md#quitting) is flushed. A failed write
   shows `QuitFailurePrompt`: Try Again repeats the write and Keep Browsing
   ends the attempt before any page was asked.
3. `askToLeaveForQuit` sends home each page that is
   [away from its row](#a-page-away-from-its-row), then has the engine run
   the leave checks window by window and records, for each window, the pages
   it held when its check began. From here no page is handed to another
   window. A refusal cancels the approvals
   already given, ends the attempt and waiting handoffs run.
4. Peeks are archived and the store is flushed again while every page still
   exists. Try Again repeats this write with the approval held. Keep Browsing
   takes back the Archive rows this attempt wrote for Peeks that are still
   open, calls `cancelLeave(windowIDs:)`, so the windows stop holding their
   pages for a quit, runs the handoffs that waited, and the attempt ends with
   nothing shut down.

   `PeekArchiveCapture` holds what the attempt changed: the rows `archivePeeks`
   added, and the rows they replaced with their places. Taking back removes an
   added row only while it is unchanged and its Peek is open, and puts a
   replaced row back where it was, so an edit made since stays.
5. `leaveCoversEveryPage` compares the pages that were asked with the pages
   the index holds now and with the pages that took input since. When a
   window holds a page it was not asked about, was never asked, or holds an
   approved page that took input after its check, the final state of
   step 4 is taken back and steps 3 and 4 run again. Only the windows that
   changed are asked: such a window has its approval cancelled and is asked
   whole, a new window is asked, and a window that holds what it was asked
   about, untouched, keeps its approval and shows no second prompt. In a
   window that is asked again, a page that showed its "Leave site?", was
   allowed to leave and took no input since has answered: its prompt is
   accepted unseen and it is not brought forward, so only the new and the
   edited pages can prompt.

   An approval also goes stale when the user was given time after it: a
   "Leave site?" was shown anywhere, or the failure prompt was up.
   `askToLeaveForQuit` then asks the approved windows once more before it
   returns, a **confirmation round**. Pages that answered a prompt stay
   answered. A page that showed nothing the first time has its `beforeunload`
   run again, so one that gained something to lose in that time, by whatever
   means, can say so. A round in which nothing was shown is the last.
6. Only then the store and the storage are frozen, downloads stop,
   `saveSessionsForQuit()` runs once and the engine terminates. Nothing suspends between the last write, the
   comparison and this step, so no page arrives in between.

Step 5 is Ody's own, as Arc's quit was not seen with a page opened during its
leave checks. It exists because new tabs and windows stay usable while a page
shows its "Leave site?" and while the failure prompt, a sheet on one window, is
up, and neither engine asks a page made after its window's check began: Core's
`WindowBrowser::AskToLeave` takes a browser's pages at its turn, its
`UnloadForQuit` runs unload handlers and no `beforeunload`, and the stub asks
the pages a window holds when its turn comes. Without the comparison a tab
opened during the first prompt, with unsaved input of its own, ended with the
quit unasked. A retried write keeps its approval as long as the pages are the
ones that were asked and none of them took input.

The input rule is Ody's own too. Arc's quit was not seen with an edit made
during its leave checks, and Chrome has the gap: a window whose check passed
stays usable while another window shows its prompt or the failure sheet is
up, and `RunBeforeUnloadForShutdown` does not ask it again. Before, text typed
into an approved page in that time ended with the quit unasked.

- **The signals** are two page events the engine maps to `PageSignal.input`.
  `PageEvent.consumedKey` is the engine's report that the page took a key
  down or a character, which the shortcut handling already reads.
  `PageEvent.interacted` carries five reports of Chromium's: a pointer press
  in the page (`DidGetUserInteraction`), a paste, from the menu too
  (`OnPaste`), a document's first user edit, however it was made
  (`OnHadUserEditsChanged`), a caret or selection change the renderer sends
  while its widget handles input (`OnTextSelectionRangeChanged`), and a user
  activation of the main frame (`FrameReceivedUserActivation`). The fourth is
  how text from an input method, dictation, the emoji picker or a text
  replacement shows: each commits through the widget's input method calls and
  moves the caret, with no key the page consumes. The fifth is how a drop
  shows: Blink raises an activation when it performs one, in the frame and in
  each of its ancestors. All five are evidence of input, not of an edit. They
  only take "already answered" away from a page, and whether anything is
  unsaved stays the page's `beforeunload` to say. The coordinator notes either for a page of
  a window that holds an approval, the window being asked included. When
  several windows are asked again they are asked one at a time, and a window
  still waiting for its turn holds no approval. A page of such a window that
  takes input stops counting as answered, so its "Leave site?" is shown at
  its window's turn.
- **A page under its own prompt gives no signal.** While a page's "Leave
  site?" is up, a key or a press that reaches it is the user dealing with the
  prompt, not an edit. `ODKEngine.signal` asks `PageRequestCenter` whether
  the page has one pending and reports nothing then. Without this a press
  beside the prompt would mark the page edited and bring the prompt back
  after it was answered.
- **The page decides.** The second ask runs the page's own `beforeunload`. A
  page without a handler, or one with nothing unsaved, shows nothing, so
  typing in an ordinary page costs no prompt. A page edited and then put in
  the background is brought forward by the engine before its prompt, as any
  asking page is.
- **No prompt from the rest.** A shortcut the page does not take and the
  answer to a prompt are no input to a page. A press in a page is, and costs
  nothing unless the page then asks.
- **It ends.** Each further prompt of a page needs input after its previous
  one, and each further round needs a prompt shown or the failure prompt up
  in the round before. A page that takes input and always prompts asks once
  more for each round of it and stops when the input does.
- **Not seen.** A change with no input behind it, in a page that already
  answered a prompt and whose document was edited before: one the page's
  script makes on its own, from a timer or the network. A script that moves
  the selection is not reported either, as the renderer sends a selection
  only while its widget handles an input event or a select-range request
  (`RenderFrameImpl::DidChangeSelection`). Chromium reports a document's user
  edits once, and the renderer's per-change report
  (`WebLocalFrameClient::DidChangeContents`) is not forwarded by content's
  `RenderFrameImpl`. Carrying it to the browser would take a Chromium patch
  and a new channel, which was left out as wider than this rule. Not traced,
  and so possibly unseen in such a page: Cut, Delete, Undo and Redo from Ody's
  menus, a spelling replacement from the context menu, and an autofill. A
  page that showed no prompt the first time is covered by the confirmation
  round instead, whatever changed it.

An attempt that ends tells the updater its relaunch was cancelled. The next
attempt starts from the first step and asks the pages again.

`terminateFromRunLoop()` schedules at most one `terminate` and none while an
attempt is active, and `applicationShouldTerminate` cancels a request that
arrives during one. Without this a second ⌘Q during a "Leave site?" ran a
second attempt after the first was refused.

`cancelLeave(windowIDs:)` is new in ODK. Core's `WindowBrowser::CancelLeave`
clears the leaving mark and resets Chrome's unload controller for each window;
the stub clears its own mark. Core has to be rebuilt with this branch: an
engine built before it does not have the method. `assemble_live_bundle` in
`scripts/lib/bundle.sh` reads the selectors `core/objc/ODYCore.h` declares for
its exported classes, compares them with the method names in the Chromium
framework, and stops with the missing ones and the rebuild command. So
`scripts/run.sh` and `scripts/package.sh` assemble no app around such an
engine, and the live adapter calls the method without asking whether it is
there.

## Freeze and discard

Briefs 42–44 added `WindowCoordinator+Lifecycle.swift`. `freeze(_:)` and
`discard(_:)` are the only callers of a page's `voteToFreeze()` and
`discard()`. Each answers from the index before it asks the engine: a content
that is presented in any window or anchors a Peek, is being made or moved, is
closing, or sits in a window that is closing, leaving or part of a quit is
refused, and loses any vote it held. `ensure` and `handOff` record that the
content was wanted and release its vote once the request goes ahead, and `requestClose` releases it before
the page is asked to close. A discarded page keeps its entry, holder,
generation and consumer, so every other path here treats it as live. The
[page lifecycle notes](../page-lifecycle/README.md) have the rest.

## Tab owners

`TabOpening`, `TabSwitching` and `TabClosing` decide what a window opens,
shows and closes: where a new tab goes and whether it comes forward, which
tab follows a close, what a selection hands to another window, and which
close is archived, undone or reopened. They build into `OdyApplication` and
hold `any TabPages`, the page operations in
`Features/Windows/TabPages.swift`. Since Phase 13B
[`SplitEditing`](../presentation/README.md#editing-a-split) and
`SavedAddresses` hold it too. Its arguments and results are a
`ContentID`, a `ContextID`, a `PageID`, a `ClosedPageSessionID`, a `URL`, an
`Ensured` and a `ClosingResult`. No page object, image or window scope
crosses it.

`WindowPages` answers it in `Features/Windows/macOS/WindowPages+TabPages.swift`.
Each answer is a lookup in the window's projection or a call to the
coordinator, so the coordinator is still the one writer of who holds a page
and the one consumer of its events.

| Asked by the tab owners | Answered with |
| --- | --- |
| `hasPage`, `isHeld`, `isLive`, `address` | The window's projection and the coordinator's index |
| `liveAddress(of:)` | The address of the tab's page in whichever window holds it, a pending one included |
| `ensure(_:)`, `ensurePresented` | `WindowCoordinator.ensure`, which uses the content's staged reopen handle |
| `stage(_:in:)`, `reclose(_:in:closed:)` | The coordinator's [reopen handles](#reopen-handles) |
| `load(_:in:)` | The held page's `load`, answering its `PageID` so the caller can ask for focus |
| `loadLive(_:in:)` | The same load in the tab's page wherever it is held. Nothing without a page |
| `handOff`, `leave` | The peer that waits for the page, found among the open windows |
| `settlesClose`, `close(_:in:finish:)` | `WindowCoordinator.settlesClose` and its closing group, which answers one `ClosingResult` |
| `unbind`, `dropEverywhere`, `forgetFrames` | Release here, a drop in every window, and every window's kept frame |

What stays in `macOS/` beside it:

- **Pages the engine made.** `PagePlacement` takes the `any Page` of a link,
  a script or a popup, asks `TabOpening` for the tab and its place, installs
  the page and asks `TabSwitching` to reveal it.
- **Openers.** `LinkPolicy`, the command bar and `PagePlacement` turn the
  opening page into a `PageID` before they call `openRouted`,
  `openInBackground` or `announce`.
- **Kept frames.** The placeholder images are `WindowPages`'s. A handoff
  drops the frame of the content that leaves.
- **Other windows.** `dropEverywhere` and `forgetFrames` reach the peers
  inside `WindowPages`. A closed row's pending creation is forgotten in
  every window through `TabClosing.forgetCreation`, a closure set in
  `WindowScope+Wiring.swift`.
- **Page locks.** `PageLocks`, in `Features/LinkRouting/`, keeps a
  `URLLockState` for each `PageID`. `PageSaving` reports each committed
  address, `LinkPolicy` asks whether the page is unlocked and `PageRouting`
  forgets a page that ended. The registrable-domain lookup is passed in by
  `ApplicationScope`, as `RegistrableDomain.of`.
- **Actions on a live page.** `TabPageActions`, in `Features/Tabs/macOS/`,
  clones the page of a duplicated tab, mutes, shares, moves a pane's page to
  a new tab and replaces a pinned address with the page's, favicon included.
  They take the page object. `TabEditing`, in `Features/Tabs/`, keeps the
  edits that only write a record: icon, name, pin and Favorite.
- **Two rules that left it in Phase 13B.** `TabDuplication` decides what a
  copy holds and where it goes: beside its tab, or at the top of the shown
  Space's list for a Favorite or a Live Folder's row, with the page's
  address and title in place of the saved ones when a pinned tab or a
  Favorite has left its address, and then without its custom name. It takes
  the page's address and title as values, and `TabPageActions` finds the
  holder, asks the page for its clone and installs it there.
  `SavedAddresses` answers Reset, Reset Pinned Tabs and a typed pinned
  address through `liveAddress` and `loadLive`. A tab has left when it keeps
  its address and its page is elsewhere, one rule in
  `WindowRecords.leftAddress(of:at:)` that `PageSaving` reads for the row's
  title too.

Decided with the move, all Ody's own, as the behaviour is unchanged:

- The interface takes the `ClosedPageSessionID` a closing group filed, not
  a `TabSessionID`. `LiveEngine.makePage` reopens by that handle, and a tab
  session ID names a live tab for [session matching](../storage/README.md#matching-restored-pages),
  which the tab owners do not do.
- One interface for the owners, sixteen operations since Phase 13B and two
  more for reopen handles, and no
  generic engine parameter. Each owner uses `ensure` or `load` and its own
  few of the rest, and a `WindowPages` conformance keeps
  `WindowCoordinator<ODKEngine>` out of their types.
- Two lookups of a tab's address stay apart. `address(of:)` reads this
  window's own pages, which is what a Favorite's close compares with its
  saved address. `liveAddress(of:)` also finds the page another window
  holds, which a shared copy, Reset and Reset Pinned Tabs need. Folding them
  into one would change one of those.
- `WindowScope` and `OpenWindows` are not named in shared code. A peer is
  reached inside the native conformer or through a closure.

## Decisions that moved with their members

Kept from `WindowModel.swift`, `ApplicationDelegate.swift`, `SidebarStore.swift`
and `SessionRestorationClient.swift`, where they stood as comments or as entries
of the [window model notes](../window-model/README.md). Brief 41 retired the
first, the third and the last of those files. Their entries keep the names
they had and say who holds the rule now. The entries for `LeaveAsk`,
`QuitUnloader` and `WindowBrowser` stood as comments in
`core/browser/window_browser.mm`, which keeps only the namespace closers
that clang-format writes. The entries from `BrowserWindowImpl` to
`BrowserWindowImpl::SetWindowFullscreen` stood as comments in
`core/browser/ui/browser_window_impl.h` and `browser_window_impl.mm`, which
keep their licence notice, the namespace closers and the include guard.

- **One consumer** (`WindowCoordinator.subscribe`, was `listen`): The stream has one consumer, so a page gets one loop for its life, delivering to whichever window holds it.
- **`PageRouting`** (was `LegacyPageRouting`), at `page.canNavigateExternally`: As Arc's `webContentCanExternallyNavigate`: only back, by the page's tab in the window that holds it.
- **`PageRouting`** (was `LegacyPageRouting`), at `page.navigationPolicy`: As Arc's `decidePolicyForWebContentFrameNavigation`: by the window that holds the page.
- **`PageRouting`** (was `LegacyPageRouting`), at `.pictureInPicture`: The app's one window for it, whichever window holds the page, or none any more.
- **`PageRouting`** (was `LegacyPageRouting`), at `.webDialogClosed`: The engine closes a page's dialog after the page, when no window holds it any more.
- **`WindowCoordinator.route`**, at `if case .closed = signal, isShuttingDown { return }`: As Arc's quit recording: pages that unload on quit leave the sidebar as it is.
- **`ensure`** (was `hasPage` and `adopt`): As Arc's ingest, in one step: the last window to select a tab takes its page from the window that holds it, or the page still being made from the window making it.
- **`handOff`** (was `adopt`): The tab's Peek comes along, as Arc's does. Ody's own, where Arc drops `takeOwnership`'s status: a page the engine didn't move stays with its holder, and so does its Peek.
- **`WindowRuntime.accepts`** (was `ensurePage`, at `if askingToClose…`): Ody's own, as Arc's wasn't seen: a closing window that is shown a page to ask about takes none back.
- **`PageRequestCenter`** (was `WindowModel.took`, before that `takeExtensionRequests`): The engine's question isn't tied to the window that showed it, so it goes where its page goes.
- **`departures`** (now the coordinator's): By page and window, when the page last left that window for another, as the creation date of Arc's placeholder content.
- **`WindowRuntime.isClosing`** (was `askingToClose`): From the eject before the window asks its pages until it closes or a page keeps it.
- **`eject`** (was `ejectPagesForClose`): As Arc's `tryToEjectWindowContentsForClosing`, before the window asks: a closing global window hands each page to the global window whose placeholder for its tab is the newest, else to the first one. A page with no window to go to, or that the engine didn't move, stays to be asked. Ody's own, where Arc's weren't seen: the order of windows without a placeholder, and a page still being made goes to a window that presents its tab, else stays. A window with a sidebar of its own neither gives nor takes: as seen in Arc, its pages end with it, a Peek's with no Archive entry.
- **`finishClose`**, at `if !runtime.isClosing { beginClose(window) }` (was `dropAll`): A window closed without being asked.
- **`WindowScope.closeUnasked`**: Ody's own, for every close Ody starts without asking. A window that holds a page away from its row, or is owed one, is asked instead, so no such page ends in `finishClose` unasked.
- **`LeaveAsk`**: One Browser at a time, so one "Leave site?" shows at a time. Ody's own, as Arc's order across Browsers wasn't traced. It owns itself until it answers, and asks each Browser with `skip_beforeunload` false.
- **`LeaveAsk::Next`**, at the `answered` callback: Chromium's controller can answer before `RunBeforeUnloadForShutdown` returns, and again with false when it is reset. Each answer is therefore posted, and one that is not for the Browser being asked is dropped.
- **`QuitUnloader`**: As `UnloadController`'s `kRunningUnload`: the next page is closed once the last one is gone. It owns itself until the list ends.
- **`WindowBrowser::Claim`**, at `AdoptTabs()`: The Browser's tabs went in before it had an observer, so each is reported once it is claimed.
- **`WindowBrowser::GetOrCreate`**, at `params.user_title`: As ArcCore keeps an ArcBrowser's window identifier: Chrome saves the title with the session, and a restored window finds its Browser by it. The Browser is made with `from_user_gesture` false.
- **`WindowBrowser::AttachWindow`**, at the fullscreen notifications: AppKit finishes its Space transition after delivering the notification, so the change is passed on from the main queue a turn later.
- **`WindowBrowser::CloseUnclaimed`**: Only a Browser that Chrome's restore made is waiting for a window, so no other is closed.
- **`WindowBrowser::WindowBrowser`**, at `ReportIfCreated`: A Browser with no window identifier is reported from a task, once Chromium has finished making it and put its first tab in.
- **`WindowBrowser::AdoptParked`**: The app's own pages were adopted as they went in, so they are passed over. Ody's own: a parked tab with no session of the last run goes to the observer as a page Chrome opened, where ADK hands every parked tab over as restored. Chrome restores a Browser's selected tab shown, so a restored one is hidden until its view joins a window, as the app's own pages are.
- **`WindowBrowser::OnTabStripModelChanged`**, at `kInserted`: A tab is reported from a task, as the app's own page is adopted right after it goes in. As ADK's restoration delegate: while a session restore is awaited a new tab is parked, not reported, and never in incognito.
- **`WindowBrowser::AdoptInserted`**, at `if (closing_)`: Ody's own. Only a tab with no page is held back while an extension's close runs. A page that has an owner is reported, so the coordinator is not left believing it is where it was.
- **`WindowBrowser::AsksToClose`**: Ody's own. A browser counts as asked by an extension's close only while the close is queued or Chromium's controller is attempting it, and a page is left to ask, so a mark that outlived its close cannot refuse a window's close or a quit.
- **`HoldsLeavePrompt`**, from `LeaveAsk::Next`: Ody's own, by the author's decision of 2026-12-28. Arc's quit was not seen with a prompt already up. The check is refused where it could have waited for the prompt's answer, because that answer belongs to the close that raised the prompt, and a quit taking it would end more than the user was asked about. It reads Chromium's queue of app-modal dialogs, the one place that knows of a prompt waiting its turn: Core's own dialog view is made only when a dialog becomes the active one. A dialog whose page is in no tab of the browser, or that Chromium has invalidated, counts for nothing.
- **`WindowBrowser::OnCloseStarted`**: Ody's own. Called from the task `PostWindowClosing` posts, right before `UnloadController::OnWindowClosing`, so `close_queued_` is true for exactly the turn in which the mark is set and the controller has not heard of the close. It is a flag of its own because the controller's idle state reads the same before a close starts and after one is abandoned.
- **`LeaveAsk::Next`**, at `ReconcileClosing`: Ody's own. The mark of an abandoned close is cleared here and not only from the task `OnLeaveDeclined` posts, so a leave check cannot pass over a browser whose close Chromium has already cancelled. It also clears a mark that a close abandoned without a refusal left behind.
- **`WindowBrowser::ReconcileClosing`**, at the empty strip: A close whose pages ask nothing leaves the controller idle and ends every tab in the same task, so an empty strip is a close that went through, not one that was abandoned, and keeps its mark.
- **`WindowBrowser::AnswersLeaveCheck`**: Ody's own. Set by `LeaveAsk` around its own question, never read from the controller's state, which Chromium's profile deletion shares (`chrome::CloseAllBrowsersWithProfile` asks the same way and then closes the window).
- **`QuitCoordinator.request`** (was `applicationShouldTerminate`): As Arc: running downloads are asked about first, then the pages; a page whose `beforeunload` handler stays cancels the quit.
- **`QuitPrompts`**: Counts the times a quit left the user free to act, a "Leave site?" shown or the failure prompt up, and remembers for each window the count when its check began. An approval older than the last such time is asked again. It also keeps which pages showed a prompt and were allowed to leave, since only those may be accepted unseen: a page that showed nothing has not answered anything.
- **`ODKEngine.asksToLeave`**: Set by `PageRouting`, as the requests live in the window scopes and the engine adapter knows none.
- **`PageImpl::DidGetUserInteraction`**: Only a pointer press is passed on. Keys arrive as `consumedKey`, and a scroll or a touch gesture edits nothing.
- **`PageImpl::OnTextSelectionRangeChanged`**: Ody's own. Besides keeping the selected text, it reports an interaction. A selection moved by input is no proof of an edit, and the quit rule does not need one: it asks the page, and the page answers.
- **`PageImpl::FrameReceivedUserActivation`**: Ody's own. Only the main frame's is passed on, as Chromium raises a subframe's on every ancestor as well, so one report covers a drop anywhere in the page.
- **`QuitDownloadsPrompt`**: Arc's words and keys: Return closes, Esc keeps browsing. Arc draws its own panel over the key window; a sheet there is Ody's, as for its quit warning. Closing lets the engine cancel them and delete their partial files, Ody's own: Arc's stay behind.
- **`QuitFailurePrompt`**: Ody's own. Arc's quit was not seen to report a failed write.
- **`ApplicationScope.flushForQuit`** (was `SidebarStore.flush`): Captures the session links, the windows and the last Space and writes every queue now, and says whether every write succeeded, so a quit can wait for them. The links are written before quitting unloads pages, as Arc's mapping is.
- **`BrowserWindow::CreateBrowserWindow`** (was `BrowserWindowImpl::InstallFactory`, in `core/browser/ui/browser_window_impl.mm`): Core's definition, since [patch 0003](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md) leaves Chrome's out of the build. Chrome calls it for each Browser, the ones it creates itself included, and gets a `BrowserWindowImpl`, which the Browser owns.
- **`BrowserWindow::FromBrowser`**: Core's definition of both overloads, which the same Chrome file held. It answers with the Browser's own window, where Chrome's looked for a `BrowserView` and a `WebUIBrowserWindow` first and fell back to this. Every Browser's window is a `BrowserWindowImpl`, so `BrowserWindowImpl::FromBrowser` casts the answer.
- **`BrowserWindowImpl`**: The window of every `//chrome` Browser in the app, with none of Chrome's views (ADR 0008 §5). The app's `NSWindow`, once attached, answers the `ui::BaseWindow` questions. The app owns its window, so nothing here opens, moves or closes it. Everything that would show Chrome UI is a no-op until the app draws its own.
- **`BrowserWindowImpl::FromBrowser`**: The window of a Browser, or null if it isn't one of ours.
- **`BrowserWindowImpl::window_browser`**: The Ody window's Browser and strip logic. Never null.
- **`BrowserWindowImpl::LocationBarImpl`**: The location bar Chrome expects every window to have. The app draws its own address field, so this one has no omnibox and shows nothing.
- **`AppWindow`**: The app's window for a Browser, or nil before one is attached and for Browsers Chrome creates itself.
- **`PostWindowClosing`**: Out of the strip's notification, as a Views window closes. The unload controller closes any tabs left, then schedules the Browser's deletion.
- **`HiddenFindBar`**: As ArcCore's `Window::CreateFindBar`: Chrome makes its find bar when a page joins a Browser whose active page is mid-find, and can't run without one, so it gets one that only keeps its controller and is never shown.
- **`BrowserWindowImpl::ModalDialogHost`** (the window's `modal_dialog_host_`): Where Chrome puts a dialog over one of the window's pages, such as print preview: the app's window. Chrome sizes print preview to fit the maximum size, which is the shown page's view, as the sizes of Arc's preview show.
- **`BrowserWindowImpl::~BrowserWindowImpl`**, at `TearDownPreBrowserWindowDestruction`: `BrowserWindow` implementations tear the Browser's features down before they go.
- **`BrowserWindowImpl::Show`**: A window already on screen stays where it is: DevTools that Chrome shows for one of its pages stay in front of it in a window of their own, as Arc's do.
- **`BrowserWindowImpl::Close`**: Called when the strip empties, when the app lets go of the window's handle, or when Chrome closes the Browser itself.
- **`BrowserWindowImpl::Close`**, at `if (window_browser_->closing())`: As ArcCore's `Window::Close`, which asks the unload controller each time: once the controller has closed the tabs, the Browser's close completes.
- **`BrowserWindowImpl::Close`**, at `StaysOpenEmpty()`: The unload controller marks an emptied Browser as closing right after this. As when the user cancels Chrome's close, it is usable again.
- **`BrowserWindowImpl::Close`**, at `OnWindowClosing()`: New pages for this window go to a new Browser from now on. The app's `NSWindow` stays open.
- **`BrowserWindowImpl::PreHandleKeyboardEvent`**: Chrome's accelerators don't run: the app's menu owns every shortcut.
- **`BrowserWindowImpl::HandleKeyboardEvent`**: The page didn't handle the key, so it may be one of the app's menu shortcuts. Without Chrome's views nothing else redispatches it.
- **`BrowserWindowImpl::IsToolbarVisible`**: The app's toolbar; `chrome.action.openPopup()` asks before it opens a popup.
- **`BrowserWindowImpl::ConfirmBrowserCloseWithPendingDownloads`**: No warning to show yet: the Browser closes, as the app already decided.
- **`BrowserWindowImpl::SetWindowFullscreen`**, at `requested_fullscreen_`: AppKit ignores a second toggle during a Space transition.
- **`ApplicationScope.freeze`** (was `SidebarStore.freeze`): After the final write nothing is written: the links are frozen before the windows let go of their pages.

## Exercising it

A debug-only rehearsal driver drove the runtime through the steps below, in
the app's own process, until brief 41 removed it with the stub's controls.
The steps went through the window and the application delegate, the paths a
click takes. They are kept as a record of what was checked.

| Step | Does |
| --- | --- |
| `bindWindows` | Names the open windows, their Spaces and profiles `$window0`, `$space0`, `$profile0` and up. |
| `openLittle`, `newTab`, `select`, `selectSpace`, `createSpace`, `pin`, `favorite`, `createProfile`, `setProfile`, `deleteProfile`, `splitTabs`, `navigate`, `goBack` | The window model's own commands, and the store's for deleting a profile. `"as"` names what a step made. `navigate` loads on the page a window holds. |
| `enterAddress` | Opens the command bar on the selected tab and performs its open action, the path an entered address takes, so it also works before the tab's page is in the window. |
| `previewArchived` | Shows Library ▸ Archive and opens an entry's preview. |
| `closeTab`, `closeTabs`, `restoreLastClosed` | ⌘W, a close of several and ⇧⌘T. |
| `closeThroughRuntime` | Closed the stores' tabs as one coordinator group and files the result with `ClosedTabs.record`. |
| `requestWindowClose` | `performClose`, which asks. The `closeWindow` step closed without asking. |
| `quit`, `scriptQuit` | A quit through `terminateFromRunLoop()`, and the answers the two quit prompts give in place of their alerts. `holding` keeps the failure prompt up for that many milliseconds before it answers, so a later step acts while it is up. |
| `reopenClosedWindow` | A storage step: opened the window a closed-window record names, through the delegate's restoring path. |
| `answerDialog`, `answerPermission` | Answer what a window presents. |
| `lockDirectory` | Makes the data directory read-only or writable, so a write fails. |
| `engine` | A control of the stub, below. Refused on the live engine. |
| `batch` | Several immediate steps in one turn. |
| `settle`, `wait`, `runtime` | Wait for creations and closes to end, wait a time, and write a labelled snapshot. |

The report gains, per `runtime` step and once more as `final`, the coordinator's
snapshot (windows, owners, entries, counts of pages, consumers, pending
creations and closing groups, and its own invariant violations), each window's projection with its count of waiting navigations,
pages with their address and history, the quit attempt, `leaveCoversEveryPage`
(whether a quit's approval covers the pages that exist, false while no quit has
asked), the stub's state, and the
checks that compare them: a projection that differs from its owner, a tab with
two pages, a close intent for a page that has ended, a duplicate Archive row,
and a stub page that ended, sits in another window or has no holder. `ending`
says whether the steps completed or the application terminated first.

An incognito window is written by counts only, as an incognito context is in
the [model's report](../tab-model/README.md#the-disposable-configuration).
Its projection is its `counts` of presented contents, pages, Peeks,
placeholders, browsers, dialogs, permission requests and waiting navigations,
and whether it can undo and reopen. Its context gives `contentCount` and `peekCount`; its index
entries and pages are counted in `privateEntries` and `privatePages`; the
stub's state leaves out its pages and its active page and counts them in
`hiddenPages`; a name bound from it is counted in `privateBound` and not
listed; a close in its context gives `handleCount` and a rejection by its
reason; and a check or violation about one of its pages says "a private page"
where an ID would stand. A step that names a page it does not hold fails with
"holds no such page" and nothing more. `RuntimePrivacy` decides this from the
window's surface and each index entry's context, and the stub's state also
leaves out a page whose window is not an open regular one.

`StubControls` gave the stub what a live engine cannot be asked for:

| Control | Effect |
| --- | --- |
| `refuseMoves` | Refuse every move, none, or those of the listed pages. |
| `holdCreations`, `releaseCreations`, `failCreations` | Keep page creations waiting, let some through, or fail them. |
| `askBeforeClosing` | Give a page a "Leave site?". |
| `download`, `openLink`, `askPermission`, `alert` | Start a download, open a link, raise a permission request or an alert from a page. `openLink` with `asks` gives the opened page a "Leave site?". |
| `holdRestores`, `deliverRestore` | Hold each new browser's restore batch, and send a held or repeated one with the session IDs given. |
| `state` | Counts of creations, moves, refusals, closes, leave checks, cancelled leaves, saved sessions, terminations and held and delivered restore batches, and each open page's window. |

The runs used a renamed copy of the bundle with its own data directory, never
an Ody in use. On the live engine a page shows a "Leave site?" only after a real
click in it, so prompts are a stub scenario; a `beforeunload` handler that only
takes time still delays the live leave check long enough to act during it, and
one that sends a beacon to a local server shows in its log whether a leave
check reached the page. A page that opens another by script needs the copy
started with `--disable-popup-blocking`, as Chromium blocks a `window.open`
that no click caused.

### Engine completeness

Run on 2026-12-27. On the live engine the prompts were answered and the page
input was sent by tool calls of the Chrome DevTools MCP attached to the
copy's debugging port, whose `handle_dialog` answers Ody's "Leave site?".
The quit itself and the two rows marked as probe came from the debug-only
probe. Two windows, each with a page that prompts:

| While the second window's prompt was up | Prompts, in order |
| --- | --- |
| Nothing | One, two, then the quit commits |
| A click in the approved page | One, two, one |
| A key in a focused field of the approved page, and typed text | One, two, one |
| Text typed into a background tab of the approved window, whose handler the input arms | One, two, then the background tab, brought forward. The approved page is not asked again |
| Paste sent to the approved page with nothing focused (probe) | One, two, one |
| Text inserted through the text input client with no key or press, in a fresh document (probe) | One, two, one |
| The same in a document edited before | One, two. **Not asked again** |
| A field's value changed by script | One, two. **Not asked again** |
| The second prompt refused | The attempt ends idle. The next quit asks both again |

On the stub, by the probe: the same control; a key and a press reported by a
page under its own prompt bring no second prompt; an approved page that is
touched is asked once more; a touched page without a handler adds no prompt;
of three windows, one touched before its turn is asked once at its turn; a
refusal in the second round ends the attempt and the next quit asks afresh.

Input to a page while its own prompt is up could not be sent on the live
engine, as the MCP refuses input to a page with an open dialog. That rule
is seen on the stub only.

### Pages away from their rows

Built on 2026-12-28 and read against `handOff`, `giveBack`, `resumeHandoff`,
`cancelClose`, `finishClose`, `askToLeave`, `askToLeaveForQuit` and
`PageEvents.handled`. **None of the three rules was run** then. The move and
its return at once ran later that day, under
[Post-migration follow-ups](#post-migration-follow-ups).

- The stub has no engine-made move.
- The live engine reports one since PR #359, and no build of that Core
  existed. The one build that has every method `ODYCore.h` declares is older.
  No Chromium was compiled for this work.
- Past the move, each rule needs a window close or a quit that Ody starts.
  The Chrome DevTools MCP can start neither, and no other tool was used.
- The owed return of a refused move and the check before an unasked close
  were added after review and read the same way. Both products were built.
  Neither was run with a page away, for the same reasons, and a refused move
  has no known cause to stage. The three rows below were run again on that
  build, as the last-tab close of the third goes through `closeUnasked`.

What ran, on that older engine in a renamed copy with throwaway data, by
tool calls of the Chrome DevTools MCP only, is that a page in its own window
is asked as before:

| Case | Result |
| --- | --- |
| Regular window. An extension closes a tab that holds typed text and has a `beforeunload` handler | "Leave site?" stays up until answered. Stay keeps the tab and its text. A second close answered Leave ends the tab |
| The same in a Little window the engine made | The same, and Leave ends the window with its only tab |
| An extension's `chrome.windows.create` gives a Little window with a normal browser, and its only tab is closed | The window ends unasked, the other windows keep their tabs and the app runs on |

To run by hand on an engine built from this Core, with an extension that
has `tabs`, two regular windows, and in the first a split whose pane has
unsaved text and a `beforeunload` handler:

1. Move the pane to the second window (`chrome.tabs.move`). It is back in
   its split at once.
2. Start a close of the second window with a page of its own that prompts,
   move the pane there while that prompt is up, and answer Leave. The pane
   is back in its split with its text, and the second window asks its own
   page once more before it closes.
3. Start a quit with another page that prompts, move the pane to the second
   window while that prompt is up, and answer Leave. The quit ends without
   closing anything, the pane is back with its text, and the next quit
   shows the pane's "Leave site?" in the first window.
4. Press ⌘W on the pane and move it while its prompt is up. The prompt
   goes, the split stays whole and the pane is back.
5. Close the first window and move the pane while another page's prompt is
   up, as in PR #359. The window stays open with the pane back.
6. Have an extension open a window (`chrome.windows.create`), which Ody
   shows as a Little window. Start a quit with another page that prompts,
   move the pane into the Little window while that prompt is up, and close
   the Little window's own tab from the extension. The Little window stays
   until the quit is answered. Answer Leave: the quit ends, the pane is back
   in its split with its text, and the Little window then closes.
7. As 6 with no quit running. The pane is back at once, and closing the
   Little window's own tab closes that window with the split left whole.
8. Close a Little window that shows no page, by Esc and by clicking another
   window, and close the last tab of a standalone and of an incognito
   window. Each closes at once, as before.

### Post-migration follow-ups

Run on 2026-12-28 on a private build of the pinned engine with this branch's
Core, in a renamed scratch copy with throwaway data. Every step in a page or
through an extension was a tool call of the Chrome DevTools MCP, and nothing
else drove the copy. It can start no quit and no window close of Ody's, and
no probe was used in its place.

**Input with no key or press.** The two reports added to
`PageEvent.interacted` were built and linked, and neither was seen firing:
their only reader is the quit, which the MCP cannot start.

| Kind | What it shows | State |
| --- | --- | --- |
| Page side, through the MCP | Eight characters with no key on the keyboard, filled into a text area, arrived as eight `insertText` inputs with no `keydown` and a selection change after each. So such text reaches a page with no key the page consumes | Run |
| Source | The renderer sends a selection to the browser only while its widget handles an input event or a select-range request (`RenderFrameImpl::DidChangeSelection`), and an input method's commit is handled as one. A drop raises a user activation in its frame and each ancestor (`DragController::PerformDrop`) | Read |
| Engine to quit | A page that takes such input after its approval is asked again | **Not run.** By hand, below |

A selection change is not an edit, and none of this says a page changed. It
says the user did something in the page, which is all the rule needs: the
page's own `beforeunload` then decides.

By hand, with two windows that each show a page with a `beforeunload`
handler that prompts once its text area holds text, such as:

```html
<title>Guard</title>
<textarea id="t"></textarea>
<script>
addEventListener("beforeunload", event => { if (t.value) event.preventDefault() })
</script>
```

Type a letter in each, so each prompts, and press ⌘Q. The first window's
"Leave site?" shows. Answer Leave, and while the second window's prompt is
up do one of these in the first window's page. Then answer Leave on the
second:

1. Nothing. The quit commits. This is the control.
2. Compose a character with an input method, as Japanese Kana, and commit
   it. The first page is asked again.
3. Dictate a word (Edit ▸ Start Dictation). Asked again.
4. Pick an emoji from the picker (⌃⌘Space). Asked again.
5. Drag a text file from Finder onto the text area. Asked again.
6. Drag text from another app onto the text area. Asked again.
7. Click in the page beside the text area. Asked again, as before this
   change.
8. Choose Edit ▸ Undo from the menu bar after typing. **It may not ask**:
   [Quitting](#quitting) lists it under Not seen, as untraced. Note what
   happens.
9. In a page whose script fills the text area from a timer, wait for it.
   **Not expected to ask.** This is the limit that stays.

In each case the second prompt of a page appears once and Stay ends the
quit with every window open. No case should show a prompt for a page that
was not touched, and none should show the same prompt twice in one round.

**A page an extension moved.** The engine reports such a move since PR #359
and no build had that Core when the rules were written, so this is their
first run. An extension window made with `chrome.windows.create` is a Little
window with a normal browser, which can take a tab of a regular window.

| Moved into the Little window | Result |
| --- | --- |
| An ordinary tab with typed text and a `beforeunload` handler | It stays there. The stored records show its row in the Little window's own list, so the page arrived with its row, as `WindowHosting.adopt` has it. The text is kept |
| A pinned tab with typed text and the same handler, shown in the regular window | `chrome.tabs.onAttached` fires for the Little window and then for the regular window. By the first read after the move the tab is back in the regular window at its place, shown and focused, with its text. The stored row is still pinned |

The pinned tab was put in the throwaway profile's records by hand before the
launch, as no MCP call pins a tab.

Not run, as each needs a native gesture or a state that could not be put on
disk: a pane of a split, which a relaunch restores only with an engine
session behind it; a second regular window, which a relaunch did not reopen
from a hand-written record; a return that waits or is refused; and every
close and quit in the list above. That an ordinary split pane goes home as
the pinned tab did is read from `adopt`, which takes only a tab with one
content.

**The review thread of PR #359 that is still open** asks that a moved page
go back to the window it left and not to another that lists it.
`WindowCoordinator.moved` gives it back to `home(of:)`, and the window it
left when there is no home. For an ordinary tab or pane the two are the same
window, as only that window lists the row. For a pinned or Favorite row any
regular window lists it and can show it, so the first one that is not
closing is home. The thread was left as it is.

### An extension's window close

Run on 2026-12-28 on two private links of the pinned engine, one with
`main`'s Core (7a5b9ec1) and one with this branch's, each in a renamed
scratch copy with throwaway data. Every step in a page or through an
extension was a tool call of the Chrome DevTools MCP, and nothing else drove
the copies. Each page reported its own `beforeunload` and `pagehide` to the
local server, and the stored records of the throwaway profile were read from
disk for the rows.

The regular window showed a split of two local pages, put in the stored
records by hand before the launch. The pane named below holds typed text and
a `beforeunload` handler that asks. An extension window made with
`chrome.windows.create` is a Little window with a normal browser, which can
take a tab of the regular window. Its own page asks too where a prompt is
named.

| Case | `main`'s Core | This Core |
| --- | --- | --- |
| The pane is moved into the extension window (`chrome.tabs.move`) with no close running | Back in its split 1 ms later with its tab ID, its text and the same document | The same |
| `chrome.windows.remove` of the extension window waits on its own page's prompt, the pane is moved in, and the prompt is answered Leave | The pane stays in that browser while the regular window goes on showing it. Its `beforeunload` is answered in 4 ms with no prompt, and it ends with the window, text and all | The pane is back in its split within the millisecond and is not asked. The window closes with its own tab. The pane keeps its tab ID, text and document |
| The same, answered Stay, then the window is closed again and answered Leave | The pane stays in that browser and is never reported. A tab made in the window after Stay is shown there. The second close ends the pane unseen as above | The pane is back within 2 ms. A tab made in the window after Stay is shown there. The second close ends the window's two tabs and leaves the pane alone |
| `chrome.tabs.move` and `chrome.windows.remove` in one turn, the window's own page not asking | The pane's `beforeunload` is answered in 6 ms with no prompt and it ends with the window 15 ms after the calls | The pane is back within 2 ms of the move and its "Leave site?" shows at home. Stay keeps it with its text and the split whole. Leave ends it. The window closes either way |
| An ordinary tab with text is moved in during the prompt, answered Leave | The tab is asked next and Stay keeps it. The engine has it in the extension window, and the regular window goes on showing it | The same prompts. The tab is shown in the extension window |
| The same, answered Stay | The tab's row stays in the regular window's list while the engine has it in the extension window | The row is in the extension window's list |
| A tab is made in the extension window during the prompt, answered Stay | The tab never gets a row | The tab has its row, as one made there with no close running |
| The extension window has two tabs that do not ask | Both end and the window closes within 50 ms. The regular window is untouched | The same |
| The extension window's page asks, answered Stay, then closed again and answered Leave | Stay keeps the tab, its text and its document. Leave closes the window. `chrome.windows.remove` returns at once without an error both times | The same |
| `chrome.windows.remove` of the regular window's browser, the pane asking | Stay keeps both panes. Leave ends that browser's tabs, the Ody window stays open, and its next row loads in a new engine browser within 40 ms | The same |

A third private link, of this Core with the queued close added, ran four of
the cases later the same day, in the same way: the pane moved in during the
prompt and answered Leave, the same answered Stay with the second close, the
move and the close in one turn answered Stay, and the tab made during the
prompt answered Stay. Each gave the result of the right-hand column, to the
same tab IDs, text, documents, prompts and stored rows. Every close in them
set the queued flag and its posted task cleared it: a flag left set would
have kept the mark after each Stay, and the tab made in the window then
would have had no row.

**Not run.** The Chrome DevTools MCP starts no window close and no quit of
Ody's, so three of the rules under [Closing a window](#closing-a-window)
were built, linked and read, and their code ran only on the path that
changes nothing, or not at all:

- The refusal of Ody's leave check at a browser an extension's close is
  still asking. `WindowBrowser::AsksToClose` was never called.
- The dropped close. `WindowBrowser::AnswersLeaveCheck` ran on every close
  above and answered no each time.
- The queued close and the leave check's own clearing of an abandoned
  close's mark. Both need a leave check of Ody's, and both need it inside
  one turn of the run loop: after `chrome.windows.remove` set the mark and
  before the posted task starts the close, or after a page refused and
  before the posted check. A native ⌘Q or window close can land there, as
  AppKit's events are served between Chromium's tasks, but no key press or
  tool call can be timed to it, so neither is a by-hand step below either.

Also not run: a return that waits or is refused, so no page stayed away
through a close; a window that shows two profiles; a second regular window;
a move into a browser whose deletion is scheduled, which Chromium refuses;
and the native quit.

The list above is the record of that run and stands as it was written. A
later run the same day, under
[A prompt that is already up](#a-prompt-that-is-already-up), sent a native
quit to a scratch copy. It found that the first rule did not hold once the
prompt had been up for half a second, changed the code, and ran step 1 and
the Stay half of step 2 below by tool. What it left unrun is listed there.

By hand, with an extension that has `tabs` and two windows that each show a
page that asks:

1. Call `chrome.windows.remove` on one window's browser from a timer and
   press ⌘Q while its "Leave site?" is up. The quit ends with every window
   open and that prompt still up. Answer Stay: the tab stays, and the next
   ⌘Q asks each page as usual. Run it again and answer Leave: that browser's
   tabs end, and the next ⌘Q asks the other window's page.
2. Press ⌘Q. While the first "Leave site?" is up, let a timer call
   `chrome.windows.remove` on the browser of the window that shows it.
   Answer Leave there and Stay on the second prompt, so the quit ends with
   both windows open. Make a tab in the first window's browser from the
   extension: it shows with its row. Type a letter in the first window's
   page and press ⌘Q again: that page is asked. On `main`'s Core the tab
   would get no row and the quit would pass that page over.
3. As 2, with Leave on both prompts. The quit completes as it does with no
   extension.

### A prompt that is already up

Two runs on 2026-12-28 are behind this section, and they are kept apart
below.

**The by-hand check of `main` (c64ea294).** The author pressed ⌘Q in a
renamed scratch copy while the Chrome DevTools MCP answered the pages'
prompts. With the "Leave site?" of an extension's `chrome.windows.remove` up
for 47 s, the quit asked the other window's page where step 1 above expects
it to end. Each prompt accepted through the MCP was then followed by
another, and the quit never completed.

**The tool run.** A renamed scratch copy with throwaway data, on three
engines: the pinned engine with `main`'s Core, a private link whose only
change was the pending-prompt test inside `AsksToClose`, and a private link
of this Core. Pages and the extension were driven through the Chrome
DevTools MCP. The quit is the one thing it cannot start, so with the
author's approval for this run a quit Apple event was sent to the copy by
its bundle identifier, after checking the process behind it. That reaches
`applicationShouldTerminate` as the Dock's Quit does and skips the "Quit
Ody?" sheet. Nothing else drove the copy, and no window close of Ody's was
started. Each page reported its `beforeunload` and `pagehide` to a local
server.

The regular window held one local page, H, alone in its browser. Where a
second window is named it is a Little window with a page A. Both hold typed
text and a handler that asks.

| Case | `main`'s Core | This Core |
| --- | --- | --- |
| H alone. Quit, Leave | One prompt. H's handler runs once more 300 ms later and is answered within 2 ms with nothing left to answer it but Ody. The app exits a second after the quit | The same |
| H alone. Quit, Stay, quit again, Leave | The app stays with H's text. The second quit asks H again and exits | The same |
| H and A. Quit, Leave on both | Each prompts once, each handler runs once more unseen, the app exits | The same |
| H and A. Quit, Leave on H, Stay on A. New text in H. Quit, Leave on both | Both pages keep their documents and text after Stay. The second quit asks both, H with its new text, and exits | The same |
| `chrome.windows.remove` of H's browser prompts H. Quit 2.5 s later | The app exits a second after the quit. H ends with its prompt unanswered and its text | The quit ends. Eight seconds on the app runs, H's tab is in its browser and its prompt is still up |
| The same, then Stay, quit again, Leave | The app has exited | H keeps its text. The next quit asks H once and exits |
| The same, then Leave, quit again | The app has exited | H ends with the extension's close. The next quit exits with no prompt |
| The same with A in its window, then Stay, quit again, Leave on both | Not run by tool. In the by-hand check A was asked | A is not asked: its handler has run no time. The next quit asks H, then A, and exits |
| `chrome.tabs.remove` prompts H. Quit 2.5 s later | The app exits a second after the quit. H ends with its prompt unanswered and its text. The link with the test inside `AsksToClose` only gave the same | The quit ends. The app runs, H's tab is there and its prompt is still up |
| The same, then Stay, quit again, Leave | The app has exited | H keeps its text. The next quit asks H once and exits |
| The same, then Leave, quit again | The app has exited | H's tab closes. The next quit exits with no prompt |
| `chrome.tabs.remove` of A, whose prompt shows, then of H, whose prompt waits behind it. Quit | Not run | The quit ends with neither page asked again. Stay on A, then Stay on H as it shows: both keep their text |
| `chrome.tabs.remove` prompts A. Quit, which asks H's window first | Not run | H's question waits behind A's prompt. Stay on A, then Stay on H as it shows, ends the quit with both pages as they were |
| Quit. `chrome.windows.remove` of H's browser 1.5 s into H's prompt. Stay. A tab made in that browser by the extension. Quit, Leave | The close is dropped and H's tab stays. Stay keeps H. The new tab is listed in the window. The next quit asks H once and exits | The same |

The first private link ran the rows of the extension's window close as
well, and the quit was refused there as on this Core. Only a quit after a
tab's close set the two apart.

One sequence that ran is not a quit at all and is not changed here:
`chrome.windows.remove` of a browser one of whose tabs has had a tab-close
prompt up for 1.5 s ends that tab unanswered, and 100 ms into the prompt it
waits for the answer. Both ran on `main`'s Core. That is Chromium's own
window close, which never reaches Ody's leave check, and it is under
[Limits](#limits).

**The repeated prompts were the tool's.** Every command of the Chrome
DevTools MCP that lists pages, `handle_dialog` among them, evaluates
`document.title` in each page with a user gesture. Blink counts that as a
user activation, Core reports it as `PageEvent.interacted`, and a page that
takes input after its approval is asked again, as [Quitting](#quitting) has
it. With one edited page and no extension, answering each prompt through
`handle_dialog` brought another after each of nine answers in three runs,
with and without text in the page. With the prompt answered by a handler set
before the quit and no command after it, the same quit showed one prompt and
exited. This is also the first run of the "Engine to quit" row under
[Post-migration follow-ups](#post-migration-follow-ups): an input report
after approval does bring the prompt back.

So in a rig a prompt that belongs to a quit is answered by `evaluate_script`
with `dialogAction`, started before the quit on a promise the page resolves
once its first `beforeunload` has been answered, and the page delays its
second `beforeunload` by 300 ms. The handler is gone by then, which is how
the first row shows the confirmation round answered by Ody. A prompt is
answered through the tool only when it is the one Ody shows. A dialog that
waits in Chromium's queue can be answered through DevTools as well, which
leaves it in the queue with nothing behind it. That was read, not run, and
it is what the prompt over an idle page in the by-hand check looks like.

**Not run.** A window close of Ody's, which shares `LeaveAsk` and has no
trigger here. A press on the prompt's own buttons: every answer came through
DevTools. A quit timed between a close and its prompt, where
`WindowBrowser::AsksToClose` decides. The prompt of a reload or of a
navigation. Leave on a prompt that had waited in the queue. The stub's same
rule, which was compiled and read.

## Limits

- Approval is kept by window and by page, for a quit and for a window's close.
  A closing window that gained a page is asked whole, so a page that already
  agreed can show its "Leave site?" a second time, and a page of it that was
  asked and gets unsaved input afterwards is not asked again. A quit shows an
  approved page no second prompt unless it took input since, as
  [Quitting](#quitting) has it. A page that keeps opening pages keeps the quit
  or the close asking.
- A page still being made when the quit commits is not waited for. Its tab is
  saved and loads at the next launch.
- A page that arrives in a closing window with its row is asked there. It is
  not handed to another regular window, even when one could take it. A page
  that arrives without its row goes back to the window that lists it.
- A page moved into a browser that an extension's close has begun to ask can
  be asked by that close before its move is reported. It goes home with its
  question in flight, so its "Leave site?" shows there though nothing at
  home is closing, and Leave ends it.
- When a close by an extension moves on to a tab that arrived after it began
  and that tab stays, the close is abandoned after the pages that had agreed
  ran their `pagehide`. They stay open as they are. This is Chromium's order
  and Core does not change it.
- Core clears a browser's closing mark when one of its pages refuses, and
  when Ody's leave check reaches the browser. A close that Chromium abandons
  any other way keeps the mark until that leave check, so a tab made in the
  browser meanwhile gets its row only then. No such way is known.
- A window's close or a quit that starts in the turn in which an
  extension's close of a browser with a page to ask is queued is cancelled
  with nothing shown. The prompt of the extension's close follows in the
  next turn.
- A quit or a window's close that meets a "Leave site?" already up ends
  without a word, and has to be asked for again once the prompt is answered.
  Windows asked before that browser have shown their prompts by then, and
  their answers are dropped with the attempt. When another window's prompt
  is up, the question of a window asked before it waits behind that prompt,
  as Chromium shows one `beforeunload` dialog at a time, and shows once that
  prompt is answered.
- `chrome.windows.remove` of a browser one of whose tabs has had a
  "Leave site?" up for half a second ends that tab unanswered. This is
  Chromium's own window close passing the page over, with no leave check of
  Ody's in it, and Core does not change it.
- A dialog answered through DevTools while it waited in Chromium's queue
  stays in the queue. It refuses a leave check of its browser until it has
  been shown and dismissed.
- An address waiting for a page is dropped with its window. When the window
  that entered it closes before the page is made, the tab's saved address
  loads.
- An alert raised by a page in a window the engine does not count as last
  active is held by Chromium until that window is active, in any Ody. A dialog
  already shown moves with its page.

## Temporary adapters

None is left. The coordinator stays. The legacy host, the ID conversions, the
event routing and the shutdown adapters went in brief 41, as the
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-3--window-and-page-runtime)
and its [rehearsal code](../../decisions/migration/cleanup/README.md#all-phases--rehearsal-code) section record.
