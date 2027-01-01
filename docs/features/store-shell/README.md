# Store-backed application and windows

Both executables use the same application and window scopes over the
[tab stores](../tab-model/README.md) and [durable storage](../storage/README.md).
See the [architecture guide](../../decisions/application/README.md) for
ownership and the [activation record](#activation) for rollout evidence.

Every launch starts this assembly, and it is the only one. `WindowModel`,
`SidebarStore` and the `SidebarState` tree are gone. `sidebar.json` and
`windows.json` are read once by the importer and not written again, and
nothing reads them after a selection exists.

## Where it lives

| Folder | Holds |
| --- | --- |
| `Features/Application/macOS/` | `ApplicationScope` (one engine, storage, the open windows, profiles), `ApplicationLaunch` (open or refuse), `ApplicationDelegate` with its quit and menu actions, `PageRouting` for engine-made pages. |
| `Features/Windows/` | `WindowRecords`, `WindowSelection` and `WindowState`: a window's view of the stores, its selection per Space and its local state. Tabs (`TabOpening`, `TabSwitching`, `TabClosing`) over `TabPages`, the [page operations they ask a window for](../window-runtime/README.md#tab-owners). No AppKit. |
| `Features/Windows/macOS/` | `WindowScope`, the root of one window's owners, and `WindowHosts`, which answers every feature's host protocol. Pages (`WindowPages`, which answers `TabPages`, `PageEvents`, `RestoredPages`), `PagePlacement` for pages the engine made, `BrowserWindows`, the registry that opens, closes and reopens windows, and `BrowserWindowController` with the composition views. |
| `Features/<feature>/macOS/Store*.swift` | One host per feature over the window's scope: commands, command bar, navigation, Spaces, sidebar rows and menus, Peek, Little Ody, Library, Live Folders, profiles, import, extensions, capture and media. |
| `Features/Storage/macOS/` | `BrowserStorage`. It opens the generation, owns the coordinator, session links, transfers, closed windows and backups. `FirstGeneration` writes a new data directory's first one. |
| `Features/LegacyImport/macOS/` | The reader of `sidebar.json` and `windows.json` with its `Legacy` records, the import's plan, audit and the choices of a refused import. |

`WindowLayoutController` is in `Features/Windows/macOS/`, in one file for
each responsibility: the sidebar, presentation, paging between Spaces, themes
and Space creation. It reads a `WindowLayoutHost`.

The store, through its `StorageCoordinator` queue, is the one writer of each
record. `WindowCoordinator` delivers a page's events to the one window that
holds it, and `PageEvents` is the only consumer there.

## Decisions

Where the legacy app had a behavior, the store-backed path keeps it. The
entries below are the places where the new records forced a choice. Those
marked **Ody's own** have no Arc behavior to follow.

### Identities and selection

- A window's selection is one focused content per Space, `[SpaceID:
  ContentID]`. A split is one tab with several contents, so the selection
  names the focused pane and the tab follows from it.
- The importer gives a single tab the legacy tab's UUID as both its tab and
  content identity where that identity is free. A legacy split record's
  identity becomes the tab's.
- The Archive keys a saved favicon by the entry's content identity.

### Window-local state

- A regular window's recency (active and created dates per content), its
  expanded folders and the Spaces whose pinned section is collapsed are saved
  with the window in the application database. They import from
  `windows.json`, travel with backups and with a closed window's record, and
  are checked against the window's own contexts when read: an identity that
  no longer resolves is dropped.
- A private window keeps all of it in memory.
- Sidebar mode, sidebar width and the window frame are native preferences
  (`SidebarChrome`), keyed by window.
- The favorites hint and the marker for a Space that came from an import are
  native preferences too.

### Closed and reopened windows (Ody's own)

Ordinary tabs belong to a window, so a closed regular window's tabs have no
other window to appear in.

- With no regular window open, opening one (⌘N, a Dock click, a link from
  another app, the launch) reopens the most recently closed regular window.
- ⇧⌘T reopens the last closed window once the window's own closed tabs are
  used up. Its menu item is on whenever either exists.
- A saved regular window that a launch does not reopen is set aside as a
  closed window, newest by recency first.
- Closing a Little window archives its tabs, as the legacy app did. Closing a
  standalone window discards its tab, as before. Both forget their saved
  record. One left open at quit and not restored is archived at the next
  launch.
- A reopened window gets fresh pages.

### Profiles

- A context whose profile the engine no longer lists is quarantined: its
  Spaces are set aside, untouched, and return when the profile does. The
  legacy app reassigned those Spaces to the default profile. No Space is
  reassigned in place.
- Deleting a profile closes its context and removes its database from the
  generation, after the engine deleted the profile.
- Changing a Space's profile is off in this path (`changesProfiles` is
  false). Recreating a whole Space in another context with recovery from an
  interruption is not built.
- A name chosen for a profile that an import created is handed to the engine
  on the launch that imported it.

### Moves across profiles

- A tab moved to a Space of another profile goes through `TabTransfers`: the
  page closes, the destination gets a tab with fresh identities and the
  source tab is retired. There is no Undo for it.
- The page's close during a transfer does not archive the tab. A transfer
  that fails before its stage is written is cancelled and leaves no record.
- A folder cannot move to another profile. The menu item and the drop are
  off.
- "Move favorite to profile" transfers into the Favorites of that profile's
  first Space, since Favorites are per Space.
- A Little window that changes profile recreates its tab in the new context.
- A Little window closes once its tab has moved to a Space of another
  profile, and so does a standalone window that sent all of its tabs to a
  regular window, as each does after a move within one profile. A window
  with a tab that did not move stays.
- Tearing a tab off moves it to the new window's ordinary list of the same
  Space.

### Spaces and folders

- Deleting a Space archives its tabs. Turning a Space into a folder puts its
  Favorites and pinned items in the folder and the window's ordinary tabs in
  a "Today" folder inside it. Another window's ordinary tabs of that Space
  move to its ordinary list of the destination Space. Undo brings the Space
  back.
- Delete Space, Space to folder and folder to Space each commit once:
  `ContextStores.removeSpace(_:after:)` and `addSpace(_:in:at:then:)` put the
  tab edits and the Space edit in one store commit with the directory change.
  A removal that would be refused, as while a transfer names the Space, is
  found by a dry run before any page closes or any window changes Space.
  Before, the tabs were archived or moved first and stayed that way when the
  Space edit was refused, with no Undo.
- A Space that is waiting for its pages to close is not counted as a
  neighbour: a second Space cannot be deleted, or take an exported Space,
  while it is the only one that would be left. Two deletions that overlapped
  across windows left no Space, and the first one's completion indexed past
  the end of the directory.
- Undo of Delete Space puts each tab back where it was with the `reopen`
  edit, which takes its contents out of the Archive, and plants the folders
  around them. Ody's own: in Arc the brought-back tab keeps its Archive row,
  and here a content is either open or archived, never both.
- Drag and drop registered no Undo in the legacy app and registers none
  here.
- Auto-archive treats a split as one tab: it is archived when none of its
  contents is shown.

### Live Folders

- What the user chose stays with the folder in its context database: hidden
  links, filters, hidden repositories and a feed's address, limit and time
  range (`folder.choices`, written with `.setFolderChoices`). The importer
  reads them from the legacy folder.
- A fetch's rows are tabs in the folder and are saved like any tab. The
  fetched request list, the time of the last fetch and the last error live
  in `StoreLiveFolders` for the launch only. A failed fetch keeps the rows
  and sets the error, so with no network the folder shows the rows it had.
- Each folder belongs to one context, so nothing carries to another profile.
- Archiving a row hides its link. Reopening it shows the link again.

### Launch

- Storage that cannot open ends the launch with an alert and leaves every
  file as it was. Nothing falls back to the JSON files. The
  [storage note](../storage/README.md#launch) has the rules.
- A context database that is newer or unreadable is quarantined alone. The
  other contexts open. The warning names the cause: a missing profile, a
  newer version, or data that could not be read. It is shown once for each
  profile and cause.
- A directory reference whose context file is gone is dropped.
- A new data directory gets its first generation from `FirstGeneration`: a
  "Personal" Space in the default profile with one tab in one window. It
  writes the same marker as the importer, so a launch cut short starts
  again.

## Activation

Brief 40 switched the launch. What it decided:

- **One selection, no fallback.** `selection.json` names the generation a
  launch opens. The first import is the only reader of the legacy files. A
  generation on disk with no selection refuses the launch instead of
  importing again, because the legacy files can be older than the
  generation. An import cut short before its selection was written is the
  exception: its marker lets the next launch discard the unselected
  generation and import once more.
- **Legacy files are kept.** Nothing deletes or rewrites `sidebar.json`,
  `windows.json`, the session file or the dated copies. An older build
  still reads them, as they were at the upgrade.
- **A way forward after new edits.** Each launch that follows a change
  takes a backup, and a browser import takes one first. Help ▸ Restore Data
  lists them. A launch that cannot open its storage offers the same backups
  in its alert, so a damaged generation does not need the app running to be
  replaced. A restore makes a new generation and keeps the old one.
- **A first import that cannot read its input** offers the current sidebar
  without its window records, or a dated legacy copy. Ody's own: the legacy
  app started empty with saving off and listed the copies in Restore Data.
- **No Space to show.** When every Space is set aside, the launch makes a
  "Personal" Space in the default profile so the app opens. The Spaces set
  aside return with their profile. Ody's own.
- **Native preferences from the import.** Sidebar mode and width per
  window, the dismissed favorites hint and the imported-Space markers are
  written to preferences once for each import, with the profile names the
  engine was still owed.
- **Private windows** have no saved record, no session link and no row in
  any file.

## Retirement

Brief 41 removed what the switch left behind. What it decided:

- **The reader stays, under its own name.** The shapes of `sidebar.json` and
  `windows.json` are `LegacySidebarFile`, `LegacyWindowRecord` and the
  `Legacy` records beside them, owned by `Features/LegacyImport/macOS/`. They
  decode and never encode. A data directory from any earlier version still
  upgrades.
- **Nothing else reads the old shapes.** The pane limit, the folder depth and
  the default profile's ID come from `OdyDomain` and ODK.
- **A build with a suffixed bundle identifier keeps its own data
  directory**, named by that identifier. A development or test build uses
  another encryption key than a release build, also when launched directly.
- **The stub names its own import records** (`StubPendingImport.json`,
  `StubPendingHistory.json`). It can share a data directory with the live
  engine, but each has a profile store of its own.
- **Preferences taken over from the `Oa` bundle identifier leave out the key
  that hands window restoration to AppKit.** AppKit starts a new restoration
  archive for the new identifier, so the first launch brings the windows
  back from the saved records.
- **The rehearsal driver, the storage fault probe and the stub's controls are
  removed**, with the members only they read: the runtime snapshot and its
  violations, queue metrics, the focus journal, the quit counters, the
  commands' coding, and the stack of undo steps that `StoreSidebarCommands`
  kept for scripted drops with the inverses composed for it. `ODY_MODEL`, `ODY_MODEL_REHEARSAL`, `ODY_STORAGE_FAULT`,
  `ODY_STORAGE_PROFILES`, `ODY_STORAGE_RECOVERY` and `ODY_STUB_RESTORE` are
  not read by any build.
- **Two dialogs are kept without a caller**: Change Profile and Switch
  Profile, for the whole-Space profile change that is not built.
- **A Little window's undocked developer tools close** as Open in moves its
  page to a window, as before the switch. The store-backed move had lost
  that.

## Exercising it

Briefs 39 and 40 were checked by a debug-only driver that ran a JSON file of
steps in the app's own process, against real windows of a renamed copy with
scratch storage and the mock keychain, and wrote a report. None of its steps
pressed a key or a mouse button. Brief 41 removed it after the last run, so
the tables below are a record and cannot be run again from this source.

The steps it had:

| Step | Does |
| --- | --- |
| `snapshot` | Reports every window (kind, shown Space, selection, pinned and ordinary outline, recency, expansion, pages), every store (counts, a digest of identities, a digest of session links, choices), closed and saved windows, restores and whether storage is frozen. |
| `menu` | Asks AppKit which responder a main menu item reaches, whether it is enabled, and sends it. |
| `openWindow`, `closeWindow`, `focusWindow`, `reopenClosedWindow`, `dockReopen`, `openLinks`, `tearOff` | Window lifecycle and launch paths. |
| `newTab`, `select`, `selectSpace`, `sidebar`, `drop`, `moveToSpace`, `transfer` | Tabs, rows, drops and moves, across profiles too. |
| `space`, `createProfile`, `deleteProfile` | Spaces and profiles. |
| `folderChoices`, `liveFolder` | A Live Folder's choices and fetches. |
| `engine`, `answerDialog` | The stub's controls and a leave prompt's answer. |
| `imports` | Read, route and apply an Arc sidebar file, and import a Chromium-family profile folder. |
| `capture`, `flush`, `backup`, `restoreBackup`, `armFault`, `scriptQuit`, `quit`, `crash` | Storage, faults and the quit. |

Each scenario started from a synthetic legacy data directory made by the
legacy app in the same rig, while it still existed: three Spaces over two profiles, two Favorites,
pinned tabs, a folder, a split, ordinary tabs, an archived tab and one
window. Each line below ran on the stub and on the live engine unless
marked.

| Scenario | Observed |
| --- | --- |
| Upgrade and relaunch | The import kept every source record: 3 Spaces, 2 profiles, 2 Favorites with 2 copies for their profile's second Space, 2 pinned, 1 folder, 1 split, 6 ordinary, 1 archived, 1 window, 10 session links. The second launch imported nothing and the identity digests were equal. On the live engine the engine's own restore bound all 10 pages. |
| Five launches in a row | Identities, saved windows, directory and selection equal each time (stub). |
| Change during restore | With restores held, a selection made by the user was kept and got a fresh page (stub). |
| Two windows on one Space | Each kept its own ordinary tabs, recency and folder expansion. Both came back after a relaunch. The closed one reopened from the ⇧⌘T item. |
| Window kinds | Standalone, incognito and Little windows each on their own Space. No incognito identity or address in any file. A link from another app opened a Little window. A Dock click with no window reopened the closed regular window. |
| Menus | 35 items reached `BrowserWindowController` or `ApplicationDelegate`, were enabled and changed stored state. |
| Leave and quit | A tab close, a window close and a quit that a page turned away each left everything as it was. Storage stayed writable and later edits were saved (stub). |
| Failed writes | A context write failing twice and an application write failing once were retried. A failed final flush with Keep Browsing kept the app running, and Try Again at the next quit finished it. The relaunch had every tab. |
| Backup and restore | Edits after a backup, a restore that froze storage, a relaunch into the restored generation, then new edits that were saved. The earlier generation stayed on disk. |
| Moves | A tab to another Space, an ordinary and a pinned tab to another profile, a split dropped on pinned and on Favorites, a tab into a folder, a new Space, Space to folder and back, a deleted Space, a tear-off, a profile created and deleted. |
| Interrupted transfer | The process killed inside the destination's write and inside the source's write: one copy of the tab after relaunch each time. |
| Crash | Killed inside a write and ended with no flush: both reopened with every flushed tab and no quarantine. |
| Live Folders | Create, fetch, hide a repository, toggle a filter, a failed fetch, a second profile's folder, choices kept over a relaunch and a restore, and choices imported from a legacy folder (stub). |
| Unreadable inputs | A malformed, newer or unreadable `sidebar.json` refused the import. A newer, superseded, truncated or unreadable application database, a bad `selection.json` and a newer manifest refused the launch. Every file was unchanged afterwards. Older schemas migrated. |

The activation cases ran after the switch, each from the same legacy
directory or from a copy already upgraded.

| Case | Observed |
| --- | --- |
| Killed before the generation is moved into place | The marker and a staged folder were left. The next launch imported, with one generation, no marker and no staged folder. A third launch imported nothing. |
| Killed before the selection is written | One generation and the marker were left. The next launch removed that generation and imported once. |
| The selection write fails | The launch was refused. The next one imported once. |
| Killed inside the import's database write | Only a staged folder was left. The next launch imported. |
| Selection deleted after use | Refused, files unchanged. The scripted choice restored the newest backup into a second generation and the next launch opened it. |
| Application database or selection damaged | Refused, files unchanged, then restored the same way. The damaged selection was moved aside. |
| Every context database damaged | Refused as having no usable context, then restored. |
| Every profile missing | The launch made a "Personal" Space and set two contexts aside. With the profiles listed again all Spaces were back. |
| `sidebar.json` damaged with a dated copy beside it | The import was refused, the scripted choice imported the copy and the damaged file was unchanged. |
| `windows.json` damaged | The import was refused, then imported the current sidebar without window records. |
| A restore that fails | With the selection write failing, and with the move into place failing, the restore reported the failure, left one generation and no staged folder, and the app kept saving. The next launch opened the original generation with the later tabs. |
| Browser import | A synthetic Arc sidebar went into an existing profile and a new one, with a backup taken first. A second read offered none of its Spaces again. A Chrome bookmarks fixture was pinned as a folder. All of it was there after a relaunch (stub). |
| Favorites by Space | A tab dropped on one Space's Favorites did not appear in the other Space of the same profile (stub). |
| Release builds | A release build of each product, with the rehearsal variables set, imported the legacy directory once, wrote no report, kept one generation over two launches and left the legacy files byte for byte. |

The earlier scenarios were repeated after the switch on both engines with
the same results, and once more after the legacy owners were removed, on the
commit before the driver went.

With the driver gone, the final source was checked from outside the process,
by what each launch left on disk, on a debug and a release build of each
product:

| Case | Observed |
| --- | --- |
| New data directory, then a relaunch | One generation of origin `firstLaunch` with one Space, one tab and one window. The relaunch opened the same generation and added a `launch` backup. |
| A legacy directory, killed with `-9` after the import, then a relaunch | One generation of origin `legacyImport` with every Space, tab and content of the fixture, one import record and no marker. The relaunch opened the same generation and imported nothing. The legacy files were byte for byte the same. |
| A damaged application database | The process stayed up on its alert, every file was unchanged and standard error named the refusal. |
| Every retired variable set | A plain launch: the import ran, no report was written and the process did not end where the fault once would have ended it. |

### After review

The first review of the pull request found that a page's `closed` event
archived its tab before the group that asked for the close settled, that
Undo of Delete Space brought back an empty Space, that a failed import
stayed in the stores, that a move to another profile left its Little window
open and empty, and that the sidebar queries held their window's scope. A
probe compiled into a scratch build of the stub, and never committed, called
the same owners the menus call and wrote the window's rows, the Archive and
the closed-tabs list after each step. It ran on the commit before each fix
and on the fixed tree:

| Step | Before | After |
| --- | --- | --- |
| Close a live split, then ⇧⌘T once | One pane came back as a tab, the other stayed archived | The split came back whole |
| Clear five rows, then one Undo | Each tab reopened and loaded in turn, the selection moved | All rows back in place, unloaded, the selection kept |
| Delete a Space holding a live, an unloaded, a pinned and a foldered tab, then Undo | The Space came back with the live ordinary tab only | Pinned tab, folder, its tab and both ordinary tabs back in place, the Archive empty; redo and a second Undo the same |
| Auto-archive with a live tab that is not shown | Archived as manual and filed with the window's closed tabs | Archived as auto, the closed tabs untouched |
| A page closes itself, alone and as a pane of a split | Filed with the window's closed tabs, with an undo step | Archived, the closed tabs untouched |
| Archive a live pinned tab, delete a folder holding a live tab, each then Undo | Not reached, the restored Space had neither | Back in place, the folder with its tab |
| Move a Little window's tab to a Space of another profile, the confirmation switched off by its own preference | The tab arrived and the empty Little window stayed open | The tab arrived and the window closed |
| Apply an import's steps (a Space with a pinned folder, pinned and ordinary tabs, and a Favorite for an existing Space), then take them back; the same after only two of three steps | Not run | The context's records and the Space list equal to the ones before |
| Close a second regular window, then list what still refers to its scope | Its sidebar queries' closures among them | No closure of the sidebar queries |

The scope of a closed window was still alive seconds after the close in both
runs, held by the window's own views.

### Closed window scopes

Phase 8 followed that question with its own baseline, at `751ba6d8` and with
disposable data. A second regular window was opened, given a tab and closed,
ten times. A probe kept a weak reference to each `WindowScope` and counted the
ones still alive 3, 10, 30, 60, 120 and 240 seconds after the last close.

| Engine | Closed scopes alive at every mark | App footprint, 3 s to 240 s |
| --- | --- | --- |
| Stub | 10 of 10 | 327 MB to 327 MB |
| Live | 10 of 10 | 850 MB to 859 MB, of which the renderers grew 252 MB to 265 MB |

So a closed scope is retained, not released late. `heap` on the stub counted
11 `WindowScope`, 11 `WindowLayoutController`, 11 `WindowHosts` and one
`BrowserWindowController`: the closed `NSWindow` and its controller were
freed. A memory graph of a three-cycle stub run showed each closed scope
reached two ways: from `BrowserWindowView.scope` in the closed window's
`NSHostingView` root, which SwiftUI's own graph and notification structures
still held, and from `WindowLayoutController.model` through a closure context.
The live engine replaces `malloc`, so `heap` and `leaks` name no Swift class
there and the graph was read on the stub only.

The retention showed no measurable memory growth and is separate from renderer
memory: each closed window's page had been handed to the remaining window, so
the renderer count followed the live pages and not the closed scopes. Phase 8
recorded it and left the fix to the window's view teardown, which is the next
section.

### Releasing a closed window

Phase 10 repeated that run at `2651d8f0` on the stub, with disposable data and
a probe that was never committed. Besides the weak references, the probe walked
each scope with reflection and kept a weak reference to every part it reached
that no open window shares, 121 per window, and it counted how often each
window's observation callbacks ran.

| Ten open, tab, close cycles on the stub | Before | After |
| --- | --- | --- |
| Closed scopes, layout controllers and `WindowHosts` alive at 3, 10 and 30 s | 10 of 10 | 0 of 10, also at 240 s |
| Parts of the closed windows alive | Not counted | 0 of 1210 at 3, 10, 30 and 240 s |
| `observeModel` runs in the closed windows while the open window commits five tabs | 80, eight a window | 0 |
| The open window's own `observeModel`, `observeWindowAppearance` and `reconcile` runs for the same five tabs | 13, 8, 13 | 13, 8, 13 |

So a closed window did not only stay in memory: it went on answering every
change to the stores. Taking one thing away at a time, five cycles each, showed
what holds it:

| Change on close | Callbacks in closed windows | Scopes alive |
| --- | --- | --- |
| Stop the observation chains only | 0 | 5 of 5 |
| Replace the hosting view's root view only | Not counted | 5 of 5 |
| Remove the hosting view from its superview | 0 | 0 of 5 |

The hosting view left installed in the layout controller's view is the holder.
`BrowserWindowController.windowWillClose` now calls
`WindowLayoutController.end()`, which stops the window tracking, cancels the
controller's tasks and tickers, marks the controller ended so a chain that was
already scheduled does nothing, and removes the hosting view. The removal
waits one turn of the main actor, so the window still orders out with its
content in place; that choice was not compared by eye with an immediate
removal. `end()` runs only from `windowWillClose`, so a close that a leave
dialog cancels ends nothing.

Three more holders showed once the scope was released:

- **Wiring closures.** 52 parts of each closed window were still alive,
  among them `WindowFeatures`, `WindowPages`, `WindowSelection`,
  `WindowPresentation` and `TabSwitching`. Eight closures in
  `WindowScope+Wiring.swift` and `WindowHosts.attachCommandBar` captured a part
  that is built after the part the closure is stored on, which closes a ring
  the scope's own release cannot open. The rule since: a closure stored on a
  part captures strongly only parts built before it in `WindowScope.init`, and
  reaches a later one through the scope, weakly.
- **The Little window.** `scope.bringToFront` captured the presenter, which
  holds the window, whose content holds the scope. It captures the window and
  the presenter weakly.
- **A chain per appearance.** `viewDidAppear` started the three observation
  chains each time, and `viewDidDisappear` never stopped them, so a window
  hidden and shown twice ran its callbacks three times over: 39 runs for five
  tabs where a fresh window runs 14. `startObserving()` starts them once.
  `follow(_:then:)` is the one place a chain reschedules itself.

The other paths, on the same build: a close cancelled from a "Leave site?"
dialog keeps the window visible, its hosting view installed and its chains
running, and the close approved afterwards releases it; a closed regular
window is released, Reopen Closed Window brings back the same window with its
three tabs, observing and showing a page, and that window is released when it
closes; a window hidden and shown twice runs 13 callbacks for five tabs before
and after; a Little window is released.

The stub needed one change to show this. A `StubPage` and its own SwiftUI view
held each other, and that view kept the environment of the window it was last
shown in, so a page dropped with its window kept 55 of the window's parts
alive. A dropped stub page now releases its view. A live page's view is not a
SwiftUI host, so this path does not exist there.

The live engine, a renamed copy on disposable data, gave the same counts: 0 of
10 closed scopes and 0 of 1210 parts alive at 3, 10, 30 and 240 s, no callback
in a closed window, a reopened window and a Little window released, and 11
callbacks for five tabs before and after two hide and show cycles. Its Core
was this branch's, compiled and linked into a scratch copy of the framework
and not built in full.

Limits:

- A close cancelled from a leave dialog was run on the stub only. The live
  engine shows that dialog after a real click in the page, which the run
  could not make.
- The unmodified source was measured on the stub only; the live baseline is
  Phase 8's table above.
- `EngineDownloadRelay` is shared by a context's windows and outlives any one
  of them by design.

## Limits

- No real key or pointer event reached a window. Browser automation cannot
  attach to an Ody copy.
- The rig starts the binary directly, so AppKit's own window restoration did
  not run. The saved-window path and the set-aside path did.
- The stub's controls ask before closing and hold restores. The live engine
  has neither, so the leave prompts and a change during a restore are the
  stub's only.
- The live engine did not fetch a Live Folder, which would load GitHub, and
  did not run the browser import.
- The refused launch's alert and its list were not driven. The scripted
  choice called the same restore.
- The final source ran no scripted step. A quit, a cancelled quit, a leave
  prompt and every pointer path were last exercised on the commit before the
  driver was removed. The commits after it remove code and add the developer
  tools fix above, which was compiled and not driven.
- The review fixes were driven only on the stub's debug build, by the probe
  described under [After review](#after-review). The live engine delivers
  each page's `closed` event on its own, so a group there settles over
  several turns of the main thread; that timing was read, not run.
- No write was made to fail, so an import was never taken back by a failed
  flush itself: the probe called the same step directly.
- No real data directory was opened. Every input was synthetic, so an
  import that a real sidebar would fail is not ruled out. The author can
  check by pointing `ODY_DATA_DIRECTORY` at a copy of a real directory.
- The step that locks the storage directory produced no failed write.
- The cross-profile move's confirmation and New Folder's name prompt are
  modal and were not part of a script.

## Temporary code

None is left from this phase. The [migration cleanup
checklist](../../decisions/migration/cleanup/README.md#phase-7--switch-and-retire)
has each removal with its evidence and the code that was kept on purpose.

Related: [Durable storage](../storage/README.md) · [Tab model](../tab-model/README.md) · [Feature owners](../feature-owners/README.md) · [App shell decisions](../app-shell/README.md).

Return to the [feature inventory](../README.md).
