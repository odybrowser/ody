# Migration cleanup checklist

Use this list when a feature stops depending on the old application model.
Each unchecked item has a caller today or still needs a decision about what
to retain. The brief numbers identify when to revisit it. Mark it complete
in the PR that removes the dependency and link the evidence. If part must
stay, name its permanent owner and why.

Paths start at `ui/Sources/Ody/` unless marked otherwise. **Keep one writer
per record and one event consumer per page** throughout the switch. The
[activation plan](../activation/README.md) keeps the existing production
writer until brief 40 and removes the remaining compatibility code in 41.

## Phase 2 · Tab model

The [candidate](../../../features/tab-model/README.md) reads a copy of the
old state. Only a disposable debug launch activates it. The new domain,
context stores, Archive and undo behavior are permanent.

- [x] **15 · Replace the one-time seed.** `LegacyBoundary/Import/` holds the
  versioned importer. `LegacyImportPlanner`, `LegacyContextBuilder`,
  `LegacyTabConverter` and `LegacyWindowChoice` plan the records,
  `LegacyImportAccounting` and `LegacyImportAudit` account for every source
  record and `LegacyImporter` writes them to a separate generation. The
  parallel conversion, `LegacyConversion` and `LegacyConvertedRecords` are
  gone. Two imports of the same fixture gave identical rows and left the
  inputs unchanged in the [storage rehearsal](../../../features/storage/README.md#exercising-it).
  The importer's own removal is tracked under Phase 4.
- [ ] **27, 41 · Consolidate close and undo.** The legacy
  `ClosedGroup` and `ArcUndoManager` still serve window commands.
  `LegacyBoundary/Candidate/Rehearsal/CandidateRehearsal+Steps.swift` is the
  only caller of `ClosedTabs.record` for runtime close results. Route real
  commands through the settled result and `WindowUndoRegistrar` before
  removing the scripted call and old registrations. Check that Undo and
  Reopen consume a split once, in either order, and a cancelled close
  creates no entry. Retain the result handling in `Features/Archive/`.
  Briefs 22–24 moved the sidebar's side: rows, menus and drops ask for a
  close, Undo and Redo as `SidebarCommand`s, and
  `LegacyBoundary/Sidebar/LegacySidebarCommands.swift` forwards them to the
  same legacy registrations. `StoreSidebarCommands` keeps each committed
  step with its inverse on a stack of its own. File those steps through
  `UndoRegistering` when it replaces the legacy commands, so closes and
  sidebar edits share the window's order, and give a folder that holds tabs
  to the close group. The menu bar and shortcuts still call `WindowModel`.
- [ ] **27–28, 41 · Remove the Library reader switch.** Follow
  `ApplicationDelegate` → `BrowserWindowController` → `WindowModel` →
  `LibraryWindowHost.reader`. Replace the optional `archive` argument,
  Restore/Delete branches and Peek guard with one scoped Archive reader
  and actions. Retire the legacy host once its other actions have owners.
  Verify restored tabs appear in the sidebar and Peek, Restore and Delete
  all address the same store.
- [ ] **39–41 · Remove parallel assembly.** Replace
  `CandidateModel` and `CandidateWindow` in `LegacyBoundary/Candidate/`,
  `WindowStyle.surface` and the delegate's `candidate`, `archive(for:)`,
  `attach` and `detach` wiring with normal application and window assembly.
  Preserve window registration, Archive subscriptions and last-private-window
  teardown. Verify a normal launch creates one model and closing a window
  ends its subscriptions. Retire the debug entry points below as well.

## Phase 3 · Window and page runtime

The [coordinator](../../../features/window-runtime/README.md) already owns
live pages on a normal launch. Keep its ownership index, handoff protocol,
leave checks, quit recovery and the ODK and Core cancellation support.

- [ ] **40–41 · Retire the legacy save path.** `StorageCoordinator` in
  `Features/Storage/` now captures and writes the candidate's records, and
  the quit sequence flushes it before the engine stops. The old path still
  serves a normal launch. Follow `ApplicationDelegate.makeQuit()` through
  `SidebarStore.flush()` and `freeze()`, `SidebarPersistence` and
  `SharedWindowsFeature/SessionRestorationClient`. Remove them at
  activation with `LegacyBoundary/Runtime/PeekArchiveCapture.swift` and the
  delegate's Peek rollback, once an abandoned quit leaves no new Archive
  row for an open Peek. Exercise a failed final write, retry, Keep Browsing
  and relaunch on the storage owner alone. Keep failure reporting and
  advance saved state only on success.
- [x] **18 · Replace the in-memory closed-window list.** `ClosedWindows` in
  `Features/Storage/` records a closing regular window's membership and
  selection in the application store. `WindowCoordinator.closedWindows` and
  `heldAtClose` are gone. `ClosedWindowRecord` stays as the value the
  coordinator hands to its `windowClosed` sink. The
  [storage rehearsal](../../../features/storage/README.md#closed-windows)
  reopened two closed windows after a relaunch without a duplicate page and
  found no private window in storage.
- [ ] **25–38, 41 · Replace the legacy host.** Move readers of the
  `pages`, `peeks` and `browsers` projections built by
  `WindowModel.runtimeChanged()` to scoped presentation state and native hosts. Move runtime injection,
  registration and close requests off `SidebarStore.runtime`. Remove the
  old `WindowModel` conformance to `WindowHost` once the replacement delivers
  events and handles page movement. Verify independent selection and partial
  split handoff with one consumer per page. Briefs 19–21 moved the page
  area: it draws a `WindowPresentation` snapshot, attaches pages through
  `PageHostLedger` and asks `FocusArbiter` for the keyboard. The projections
  stay for the toolbar, Peek, Little Ody, the Library and the boundary
  adapters listed under Phase 5.
- [ ] **30 · Move the waiting navigation.** `WindowModel.queuedNavigations`
  and `LegacyBoundary/Runtime/QueuedNavigation.swift` keep an address entered
  before a tab's page reaches the window, and `created`, `took` and `missed`
  consume it. Give it to the navigation owner with the request it waits on,
  then remove the type and the selection observers' call that drops it.
  Verify with held creations that the newest of two windows' addresses loads
  whichever window gets the page, and that an address entered during a quit's
  leave check loads once after Keep Browsing and not on a later transfer.
  Briefs 19–21 left it in place: no navigation owner exists before brief 30.
  The presentation reads a waiting page as `creating` or `held` and never
  reads the queue.
- [ ] **39 · Remove identity shortcuts.** Replace `WindowStyle.kind`,
  `WindowModel.key(for:)`, `holder(of:)` and `membership()` conversions that
  treat a legacy tab UUID as a content ID. Pass the actual context and
  embedded content ID. Once `WindowModel` and `SidebarStore` stop inferring
  context, retire the content-only `ContentIndex.key(of:)` and its
  `contexts` lookup. Keep the page-ID lookup. Verify a split with distinct
  tab and pane IDs across a move and restore. Briefs 19–24 pass real tab,
  content, pane, Space and context IDs through `Features/Presentation/` and
  `Features/Sidebar/`. The conversion from a legacy UUID now happens only in
  `LegacyBoundary/Presentation/` and `LegacyBoundary/Sidebar/`. The members
  named above keep their callers in `WindowModel` and the coordinator.
- [ ] **30–32, 36 · Transfer page callbacks.** Replace
  `LegacyBoundary/Runtime/LegacyPageRouting.swift` and its delegate install
  call as navigation, dialogs, DevTools and media acquire their owners.
  Check the `ODKEngine` hooks for page start, interception and teardown.
  Preserve synchronous navigation decisions, readiness, URL lock cleanup,
  picture-in-picture and a single reply from the current holder after a move.

## Phase 4 · Storage and migration

The [storage candidate](../../../features/storage/README.md) writes its own
directory beside the legacy JSON, which stays the production writer until
brief 40. Keep `OdyPersistence`, the stores and coordinator in
`Features/Storage/`, session matching in `Features/Sessions/` and transfers
in `Features/Transfers/`.

- [ ] **39–41 · Give storage its permanent assembly.**
  `LegacyBoundary/Candidate/Storage/` holds `CandidateStorage`, its launch
  and Restore Data extensions and `CandidateStorageLaunch`, which open the
  selected generation, run the first import and write
  `StorageLaunch.report.json`. `CandidateModel.make` wires them. Replace
  them with normal application assembly that opens storage before any
  window and reports a refused store to the user. Verify a normal launch
  opens one generation, imports once and never falls back to JSON after a
  selection exists.
- [ ] **40–41 · Remove the legacy window's storage hooks.** `SidebarStore`
  carries `restoreMatcher`, `storageCapture` and `blocksProfileDeletion`.
  `WindowModel.ensureBrowser` registers a window with the matcher,
  `receive(_:in:)` asks it before the old session mapping and `created`
  reports an on-demand page through `fallback`. `CandidateModel.make` sets
  all three. Let the window owner call `SessionReconciler` and the stores
  directly, then delete the hooks and the old mapping branch. Verify each
  restored page binds once, a claim on a per-window copy is no longer
  refused and a profile with an unfinished transfer cannot be deleted.
- [ ] **40–41 · Give Restore Data one source.** `ApplicationDelegate.restoreData`
  chooses between `CandidateStorage.restoreData` and
  `LegacyBoundary/Storage/LegacyRestoreData.swift`, which lists the JSON
  copies. Remove the legacy source and the choice when storage is the
  writer. Decide then how long the old JSON copies stay listed for recovery.
  Verify a verified backup restores, a damaged one cannot be chosen and the
  restore relaunches into the new generation.
- [ ] **40–41 · Retire or keep the importer.** `LegacyBoundary/Import/` and
  `ApplicationDatabase+LegacyImport.swift` in `ui/Sources/OdyPersistence/Application/`
  read the JSON files and record the mapping. Keep them as the supported
  upgrade reader for as long as a release can meet legacy data, with a
  permanent owner outside `LegacyBoundary/`. Drop the readers the importer
  borrowed from `SidebarPersistence` and `SessionRestorationClient` when
  those types go. Verify an upgrade from a legacy fixture twice.
- [ ] **40 · Decide what activation retains.** The candidate keeps every
  earlier generation, the saved-window rows of Little and standalone
  windows the import found, the stored session links of a quarantined
  context and no assets in backups. A reopened closed window recreates its
  pages on demand and eviction from the closed list archives ordinary tabs
  as automatic. Whole-Space moves between profiles are not offered. Settle
  each with the activation plan and record the owner here.
- [ ] **39 · Remove storage fault injection.** `FaultProbe` and
  `StorageFault.injected` in `ui/Sources/OdyPersistence/` fail or kill a
  named database's next write. `CandidateConfiguration.launchFault` and
  `availableProfiles` read `ODY_STORAGE_FAULT` and `ODY_STORAGE_PROFILES`.
  Remove both variables, the probe's calls in `ApplicationDatabase` and
  `ContextDatabase` and the scripted profile list, unless a maintained
  verification tool takes them over. Verify the variables no longer change
  a launch.
- [ ] **39 · Remove the storage rehearsal.** `StorageStep`,
  `StorageRehearsal*` and `StorageReport*` in
  `LegacyBoundary/Candidate/Rehearsal/`, the `reopen` entry on
  `RehearsalShell` and the write-policy override belong to the scripts.
  In `odk/Sources/ODKStub/`, `StubRestores` holds restore batches for
  `ODY_STUB_RESTORE=hold` and the `holdRestores` and `deliverRestore`
  controls. Remove them with the script paths below. Keep the stub's
  ordinary restore delivery.

## Phase 5 · Presentation and sidebar

The [presentation](../../../features/presentation/README.md) and the
[sidebar outline](../../../features/sidebar-outline/README.md) run on a
normal launch over the legacy records. Keep `Features/Presentation/` and
`Features/Sidebar/` with their `macOS/` folders. The adapters below go when
the stores are the records.

- [ ] **39–41 · Replace the presentation source.**
  `LegacyBoundary/Presentation/LegacyPresentationSource.swift` and
  `LegacyPaneValues.swift` answer from `SidebarState` through
  `WindowModel.presentedTab`, `paneAvailability` and `commitPaneProportions`.
  Build each window's `WindowPresentation` over `StorePresentationSource`
  and delete the three members with the source. Verify a pinned split shown
  in two windows keeps a focus per window, a resize in one stays there until
  it is committed, and the committed proportions reach both.
- [ ] **26–32, 38, 41 · Move the pane chrome.** `LegacyPaneView`,
  `LegacyPageCard` and `LegacyPaneSurfaces` in `LegacyBoundary/Presentation/`
  draw a pane's top bar, find, toasts and developer mode from `WindowModel`.
  Move each with its feature, then let the pane views take a `PaneSurfaces`
  alone. Verify a split's bars, find in one pane and a toast over the
  focused pane.
- [ ] **41 · Give page hosts and focus their owner.** `SidebarStore.pageHosts`
  holds the application's `PageHosts`, `LegacyPageRouting` feeds its
  readiness and reports closes, and `WindowModel.focus` reads its blockers
  from the window model's `commandBar`, `dialog`, `extensionRequest` and the
  sidebar preview. Move the ledger and readiness to application assembly and
  each blocker to its feature. Verify one host per page across a tab switch,
  a move between windows and a Peek's collapse, that the command bar keeps
  the keyboard while a page loads under it, and that a new tab's page takes
  it when its host attaches.
- [ ] **39–41 · Replace the sidebar adapters.** `LegacySidebarQueries`,
  `LegacyTabRow`, `LegacySidebarCommands` and `LegacyDrop` in
  `LegacyBoundary/Sidebar/` answer `SidebarQueries` and `SidebarCommands`
  from `WindowModel`. Give each window a `WindowSidebar` over
  `StoreSidebarQueries` and `StoreSidebarCommands`, and move the commands
  their fallback still takes. Verify the two outlines agree on an imported
  profile, a drop that the records no longer allow moves nothing, and Undo
  restores a split pin, a split's sizes after a join, a replaced pane, a
  deleted folder, an unnamed folder's first name and a tab taken out of a
  live folder.
- [ ] **27, 30, 32, 35, 36 · Move the row chrome.** `SidebarRowChrome` in
  `Features/Sidebar/macOS/` and `LegacyRowChrome`, `LegacyUnreadBadge` and
  `LegacyLiveFolderMenu` in `LegacyBoundary/Sidebar/` supply what the queries
  do not: favicon images, the tab menu, preview anchors, the unread badge
  and a live folder's options. Remove a member when its feature owns the
  view, and the protocol with its last member.
- [ ] **25, 30, 32, 41 · Migrate the remaining sidebar views.**
  `SidebarView.swift`, `SidebarHeader.swift`,
  `App/{SidebarPagingContainerView,SidebarSpacePage,SpaceNameRow,SidebarPageRows,SidebarTray,PagedHover}.swift`
  and `SidebarUI/{SidebarDock,PinnedExtensionsGrid,TabFavicon,SplitViewCountBadge,FolderDeletion,SpaceDeletion}.swift`
  were split into smaller files and still read `WindowModel`. Move each to
  its feature's queries. Verify the swipe between Spaces, the dock and a
  Space's deletion prompt.
- [ ] **40 · Switch Favorites to the Space's list.** The legacy adapter
  reports a profile's shared grid as `FavoritesList.Membership.profile`. The
  store queries report `.space`. The grid pages by whichever it is given, so
  the switch needs no view change. Verify two Spaces on one profile each
  show their own Favorites and the grid travels between them.
- [ ] **41 · Move the drag session's owner.** `WindowModel.sidebarDrag` makes
  the window's `SidebarDrag` and supplies its conditions from the Library
  and the window's kind. Let window assembly own it. Keep the session
  native and free of records.
- [ ] **39 · Decide where a join's inverse lives.** `TabStore` derives no
  inverse for `join`, `separate` and `removeItems`, so
  `Features/Sidebar/SidebarReversals.swift` composes one for
  `SidebarDropPlan.Steps.reversal`, for separation and for a deleted folder,
  and `StoreSidebarCommands` prefers the store's when there is one. Give the
  domain the inverses or keep the composition as the permanent rule, and
  record which. A folder's name and a move out of a live folder are settled:
  the domain derives both, with `unnameFolder` and a link on the restored
  place. Verify with the stored undo steps in the
  [sidebar rehearsal](../../../features/sidebar-outline/README.md#exercising-it).
- [ ] **39 · Remove the presentation and sidebar rehearsals.**
  `LegacyBoundary/Presentation/Rehearsal/` and
  `LegacyBoundary/Sidebar/Rehearsal/` hold the steps and reports. In
  `odk/Sources/ODKStub/`, the `describe` control and `StubPage.describe`
  set a page's title, icon and playback, and the `fullscreen` control and
  `StubPage.setFullscreen` its fullscreen origin. Remove them with the
  script paths below. Keep the stub's `exitFullscreen`.

## All phases · Rehearsal code

Use these paths until the [full rehearsal](../activation/README.md) has
equivalent coverage. The scripts are debug-only. Some support code is
compiled outside the debug guards.

- [ ] **39 · Remove the launch and script paths.** Retire
  `CandidateConfiguration`, `ODY_MODEL=candidate`, `ODY_MODEL_REHEARSAL`,
  both `LegacyBoundary/{Candidate,Runtime}/Rehearsal/` directories and
  `ApplicationDelegate.rehearsalShell`. Remove scripted answers and delays
  in `QuitDownloadsPrompt` and `QuitFailurePrompt`. Keep the real prompts
  and `ODY_DATA_DIRECTORY` isolation. Verify old flags no longer run steps
  or write reports.
- [ ] **39 · Disconnect fault injection.** Trace `AppEngine.engineControl`
  through `ui/Sources/OdyStub/main.swift` into `odk/Sources/ODKStub/`.
  Remove `StubControls` and its callers in `StubBrowserApplication` and
  `StubPage`, including the open-page registry, counters, forced refusals
  and held creations, unless a maintained verification tool takes them
  over. Keep the stub's normal page lifecycle, leave and cancellation behavior.
- [ ] **39 · Review reporting helpers.** Check `RuntimeSnapshot`,
  `WindowCoordinator+Violations.swift` and the attempt, leave-check and
  failure history in `QuitCoordinator`. Remove report-only data collection
  with its last reader. Keep any independently used diagnostics with an
  explicit owner and the same private-data protections. Update the source
  lists in `ui/Package.swift` when files move or disappear.

## Final check · Brief 41

Search from the repository root for leftover entry points and dependencies.

```sh
rg -n 'LegacyBoundary|Candidate(Model|Window|Configuration|Storage)|Rehearsal|MODEL_REHEARSAL|StubControls|engineControl' ui odk
rg -n 'LegacyPageRouting|PeekArchiveCapture|LibraryWindowHost|ArcUndoManager|WindowModel|Sidebar(Store|State|Persistence)' ui/Sources
rg -n 'FaultProbe|STORAGE_(FAULT|PROFILES)|STUB_RESTORE|StubRestores|restoreMatcher|storageCapture|blocksProfileDeletion|LegacyRestoreData' ui odk
rg -n 'pageHosts|sidebarDrag|rowChrome|paneSurfaces|presentedTab\b|paneAvailability|commitPaneProportions' ui/Sources
```

Review each hit, including package entries and retained readers. Build
`OdyStub` and `OdyLive` in debug and release. On isolated copies verify
upgrade, rollback, relaunch, multi-window handoff, close and cancelled quit.
Update the feature notes and link the cleanup PRs here.
