# Store-backed application and windows

Brief 39 of the [switch and retire plan](../../decisions/migration/activation/README.md)
built the application and window assembly that runs on the [tab
stores](../tab-model/README.md) and the [durable storage](../storage/README.md)
with no legacy owner behind it. Brief 40 made it the launch of every build.
This page records what it is, the decisions made while building it, what
the rehearsals showed and what is still open.

Every launch starts this assembly. It is the only writer: the legacy owners
are never built, `sidebar.json` and `windows.json` are read once by the
importer and not written again, and nothing reads them after a selection
exists. The legacy assembly still compiles until brief 41 removes it.

## Where it lives

| Folder | Holds |
| --- | --- |
| `Features/Application/macOS/` | `ApplicationScope` (one engine, storage, the open windows, profiles), `ApplicationLaunch` (open or refuse), `ApplicationDelegate` with its quit and menu actions, `PageRouting` for engine-made pages. |
| `Features/Windows/` | `WindowRecords`, `WindowSelection` and `WindowState`: a window's view of the stores, its selection per Space and its local state. No AppKit. |
| `Features/Windows/macOS/` | `WindowScope`, the root of one window's owners, and `WindowHosts`, which answers every feature's host protocol. Pages (`WindowPages`, `PageEvents`, `RestoredPages`), tabs (`TabOpening`, `TabSwitching`, `TabClosing`), `BrowserWindows`, the registry that opens, closes and reopens windows, and `BrowserWindowController` with the composition views. |
| `Features/<feature>/macOS/Store*.swift` | One host per feature over the window's scope: commands, command bar, navigation, Spaces, sidebar rows and menus, Peek, Little Ody, Library, Live Folders, profiles, import, extensions, capture and media. |
| `Features/Storage/macOS/` | `BrowserStorage`, moved out of the candidate's folder. It opens the generation, owns the coordinator, session links, transfers, closed windows and backups. |
| `Features/Application/macOS/Rehearsal/` | The debug driver described under [Exercising it](#exercising-it). |

`ui/Sources/Ody/App/WindowLayoutController.swift` now reads a
`WindowLayoutHost` and serves both assemblies.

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
- Tearing a tab off moves it to the new window's ordinary list of the same
  Space.

### Spaces and folders

- Deleting a Space archives its tabs. Turning a Space into a folder puts its
  Favorites and pinned items in the folder and the window's ordinary tabs in
  a "Today" folder inside it. Another window's ordinary tabs of that Space
  move to its ordinary list of the destination Space. Undo brings the Space
  back.
- Drag and drop registered no Undo in the legacy app and registers none
  here. `StoreSidebarCommands` keeps its own stack unwired.
- Auto-archive treats a split as one tab: it is archived when none of its
  contents is shown.

### Live Folders

- What the user chose stays with the folder in its context database: hidden
  links, filters and hidden repositories (`folder.choices`, written with
  `.setFolderChoices`). The importer reads them from the legacy folder.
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
- A directory reference whose context file is gone is dropped and reported
  in the launch report.
- A new data directory still gets its first generation from the importer
  over an initial legacy state. Brief 41 gives that its own path.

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

## Exercising it

Debug builds only. A release build has none of it.

| Variable | Effect |
| --- | --- |
| `ODY_MODEL_REHEARSAL=<file>` | Runs the file's steps and writes `ShellRehearsal.report.json`. With it set, a refused launch exits with status 1 and no alert, and the quarantine warning is skipped. |
| `ODY_STORAGE_RECOVERY=<index>` | A refused launch restores that entry of its alert's list and exits 0, or exits 2 when there is none. |
| `ODY_STORAGE_PROFILES`, `ODY_STORAGE_FAULT`, `ODY_STUB_RESTORE` | As in the [storage note](../storage/README.md#exercising-it). The fault also takes `generation` and `selection`, which fail or end the process before a generation is moved into place and before a selection is written. |

Each is read only with an `ODY_DATA_DIRECTORY` that resolves outside
Application Support.

`StorageLaunch.report.json` records how the storage opened: the outcome,
whether it imported, the import's counts, quarantined contexts and dropped
references.

The steps run in the app's own process against real windows of a renamed
copy with scratch storage and the mock keychain. None presses a key or a
mouse button.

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
legacy app in the same rig: three Spaces over two profiles, two Favorites,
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
the same results.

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
  choice calls the same restore.
- No real data directory was opened. Every input was synthetic, so an
  import that a real sidebar would fail is not ruled out. The author can
  check by pointing `ODY_DATA_DIRECTORY` at a copy of a real directory.
- The step that locks the storage directory produced no failed write.
- The cross-profile move's confirmation and New Folder's name prompt are
  modal and were not part of a script.

## Temporary code

The legacy assembly, the rehearsal driver and the launch switch each have a
removal condition in the [migration cleanup
checklist](../../decisions/migration/cleanup/README.md#phase-7--switch-and-retire).

Related: [Durable storage candidate](../storage/README.md) · [Tab model candidate](../tab-model/README.md) · [Feature owners](../feature-owners/README.md) · [App shell decisions](../app-shell/README.md).

Return to the [feature inventory](../README.md).
