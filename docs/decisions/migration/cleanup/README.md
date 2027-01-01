# Migration cleanup checklist

This list tracked what depended on the old application model while the
[migration](../README.md) ran. Brief 41 closed it: every item of briefs 01–41
is checked, with what replaced the code, where the evidence is and what was
kept on purpose. Use it now as the record of the retirement. The optional
[engine optimizer](#phase-8--engine-optimizer) added one open decision and no
temporary code. The optional [domain modules](#phase-9--domain-modules) review
removed 47 unused import lines and no code. The
[feature layout](#phase-11--feature-layout) moved the last files outside
`Features/` and introduced no temporary code. Items checked before it name
the paths of their time.

Paths start at `ui/Sources/Ody/` unless marked otherwise. **One writer per
record and one event consumer per page** held throughout the switch: the
stores write each record through the storage, and `WindowCoordinator`
delivers a page's events to `PageEvents` in the one window that holds it.

Evidence is named the same way in every item:

- **Searches** are the [final check](#final-check--brief-41) at the end of
  this page, run on the final source.
- **Rehearsal** is the scripted run of the
  [store-backed application](../../../features/store-shell/README.md#exercising-it) on both engines. Its last
  run was on the commit that had the legacy owners removed and the driver
  still in place.
- **Final run** is the check of the final source from outside the process,
  in the same section of that note.

## Phase 2 · Tab model

The [tab model](../../../features/tab-model/README.md) is what Ody runs on.
The domain, context stores, Archive and undo behavior are permanent.

- [x] **15 · Replace the one-time seed.** `LegacyBoundary/Import/` holds the
  versioned importer. `LegacyImportPlanner`, `LegacyContextBuilder`,
  `LegacyTabConverter` and `LegacyWindowChoice` plan the records,
  `LegacyImportAccounting` and `LegacyImportAudit` account for every source
  record and `LegacyImporter` writes them to a separate generation. The
  parallel conversion, `LegacyConversion` and `LegacyConvertedRecords` are
  gone. Two imports of the same fixture gave identical rows and left the
  inputs unchanged in the [storage rehearsal](../../../features/storage/README.md#retired-scaffolding).
  The importer's own removal is tracked under Phase 4.
  Brief 41 moved the importer to `Features/LegacyImport/macOS/`; see Phase 4.
- [x] **27, 41 · Consolidate close and undo.** `ClosedGroup` and
  `ArcUndoManager` are gone. `TabClosing` files each settled close through
  `ClosedTabs.record`, and `WindowUndoRegistrar` registers the step on the
  window's undo manager. The sidebar's Undo and Redo commands go to that
  manager too. Moves, Space edits and a Peek's close register through
  `UndoRegistering`. A drop registers no Undo, as before the migration, so
  the stack `StoreSidebarCommands` kept for the scripts was removed with
  its command path. Searches 1 and 2. Rehearsal: a tab close that a page
  turned away left everything as it was, and a closed window reopened from
  the ⇧⌘T item. Not exercised through the menu after the switch: Undo and
  Reopen of one closed split in either order.
- [x] **27–28, 41 · Remove the Library reader switch.** `LegacyLibraryHost`
  and the optional `archive` argument are gone. `StoreLibraryHost` answers
  the Library from `WindowArchive`, and Restore, Delete and Peek on an
  archived row all address the stores. Search 2.
- [x] **39–41 · Remove parallel assembly.** `CandidateModel`,
  `CandidateWindow`, `WindowStyle.surface` and the delegate's candidate
  wiring are gone. `ApplicationLaunch` builds one `ApplicationScope` and
  `BrowserWindows` one `WindowScope` for each window, which recognizes the
  window in its stores and ends its subscriptions when it closes. An
  incognito store ends with its last window. Search 1. Rehearsal: window
  kinds, two windows on one Space.

## Phase 3 · Window and page runtime

The [coordinator](../../../features/window-runtime/README.md) owns live
pages. Its ownership index, handoff protocol, leave checks, quit recovery
and the ODK and Core cancellation support are permanent.

- [x] **40–41 · Retire the legacy save path.** `SidebarStore.flush()` and
  `freeze()`, `SidebarPersistence` and `SessionRestorationClient` are gone.
  The quit flushes `ApplicationScope.flushForQuit()` and freezes the
  storage only when it commits. `PeekArchiveCapture` became
  `QuitPeekArchive` in `Features/Application/macOS/`, its permanent owner:
  it archives open Peeks for the quit and takes the rows back when the quit
  is abandoned. Search 2. Rehearsal: failed writes, Keep Browsing, Try
  Again and the relaunch.
- [x] **18 · Replace the in-memory closed-window list.** `ClosedWindows` in
  `Features/Storage/` records a closing regular window's membership and
  selection in the application store. `WindowCoordinator.closedWindows` and
  `heldAtClose` are gone. `ClosedWindowRecord` stays as the value the
  coordinator hands to its `windowClosed` sink. The
  [storage rehearsal](../../../features/storage/README.md#closed-windows)
  reopened two closed windows after a relaunch without a duplicate page and
  found no private window in storage.
- [x] **25–38, 41 · Replace the legacy host.** `WindowModel` and its
  `WindowHost` conformance are gone. `WindowHosting` is each window's
  `WindowHost`, `WindowPages` projects the runtime for the window's views
  and `PageEvents` is the one consumer of a page's events. Nothing reads
  `SidebarStore.runtime`. Search 2. Rehearsal: two windows on one Space and
  the moves.
- [x] **30 · Move the waiting navigation.** `WindowModel.queuedNavigations`
  and `LegacyBoundary/Runtime/QueuedNavigation.swift` are gone.
  `Features/Navigation/WaitingNavigations.swift` keeps an address entered
  before a tab's page reaches a window, with the request it waits on, and
  `WindowWaitingNavigations` is each window's view of it. `created`, `took`
  and `missed` consume it through the navigation owner, and the presentation
  change feeds it in place of the selection observers' call. With held
  creations the newest of two windows' addresses loaded in the window that
  got the page, a tab closed while waiting loaded nothing, and an address
  entered during a quit's leave check loaded once after Keep Browsing and not
  on a later transfer, in the
  [feature rehearsal](../../../features/navigation/README.md#exercising-it).
- [x] **39 · Remove identity shortcuts.** `WindowStyle.kind`,
  `WindowModel.key(for:)`, `holder(of:)` and `membership()` are gone.
  `WindowRecords.key(of:)` gives a content's key with the context of the
  store that holds it. `ContentIndex.key(of:)` by content alone and its
  `contexts` lookup had no caller left and were removed. The lookup by page
  stays. Search 2. Rehearsal: the identity digests, which cover a split's
  content IDs, were equal over a relaunch, and a split was dropped on
  pinned and on Favorites.
- [x] **30–32, 36 · Transfer page callbacks.** `LegacyPageRouting` is gone.
  `PageRouting` in `Features/Application/macOS/` installs the `ODKEngine`
  hooks for page start, interception and teardown. A navigation decision
  and the Back rule are answered by the window that holds the page, through
  its `LinkPolicy` and navigation host. Readiness, URL locks, developer
  tools and picture-in-picture follow the page by its ID. Search 2.

## Phase 4 · Storage and migration

The [storage](../../../features/storage/README.md) is the launch path and
the only writer. `OdyPersistence`, the stores and coordinator in
`Features/Storage/`, session matching in `Features/Sessions/` and transfers
in `Features/Transfers/` are permanent.

- [x] **39–41 · Give storage its permanent assembly.** `BrowserStorage`,
  its launch, backup and Restore Data extensions, `StorageLaunch` and
  `FirstGeneration` are in `Features/Storage/macOS/`. `ApplicationLaunch`
  opens it before any window and refuses with an alert. `CandidateModel`
  and the `StorageLaunch.report.json` write are gone. Final run: one
  generation after an upgrade and after a relaunch, no second import and
  no report file.
- [x] **40–41 · Remove the legacy window's storage hooks.** `restoreMatcher`,
  `storageCapture` and `blocksProfileDeletion` are gone with `SidebarStore`.
  A `WindowScope` registers its browser with `SessionReconciler`,
  `WindowHosting` reports an on-demand page, `RestoredPages` resolves each
  batch, and `StoreProfilesHost` asks the transfers before a profile is
  deleted. Search 3. Rehearsal: the live engine's restore bound all ten
  pages after the upgrade.
- [x] **40–41 · Give Restore Data one source.** `LegacyRestoreData` and the
  choice between two sources are gone. Help ▸ Restore Data reads
  `BrowserStorage.restoreData`, the storage's backups. The dated JSON
  copies are offered in one place only: the alert of a first import that
  cannot read its input, through `LegacyRecovery`. Search 3. Rehearsal:
  backup and restore, and a restore that fails.
- [x] **40–41 · Retire or keep the importer.** Kept, as the supported
  upgrade reader for as long as a release can meet `sidebar.json` and
  `windows.json`. Its permanent owner is `Features/LegacyImport/macOS/`,
  with `ApplicationDatabase+LegacyImport.swift` and
  `LegacyImportRecords.swift` in `ui/Sources/OdyPersistence/Application/`
  for the mapping it records. The shapes it decodes are its own `Legacy`
  records, which never encode. Nothing else names them. Final run: an
  upgrade from a legacy fixture on a debug and a release build of each
  product, with the legacy files byte for byte the same.
- [x] **40 · Decide what activation retains.** Settled with the
  [activation](../../../features/store-shell/README.md#activation).
  `BrowserStorage` keeps every earlier generation on disk and deletes none.
  A Little or standalone window the import found is archived or discarded
  at the first launch and its saved row retired, by `BrowserWindows`. A
  quarantined context keeps its stored session links with its file.
  Backups hold no favicons, which are fetched again. A reopened closed
  window recreates its pages on demand, and eviction from the closed list
  archives ordinary tabs as automatic, in `ClosedWindows`. Whole-Space moves
  between profiles stay off.
- [x] **39 · Remove storage fault injection.** `FaultProbe`,
  `StorageFault.injected`, the probe's calls in `ApplicationDatabase`,
  `ContextDatabase`, `GenerationStaging` and `StorageSelection`, and the
  readers of `ODY_STORAGE_FAULT` and `ODY_STORAGE_PROFILES` are gone.
  Search 3. Final run: with every retired variable set, a launch that the
  fault once ended ran on and imported as usual.
- [x] **39 · Remove the storage rehearsal.** The steps, the reports, the
  write-policy override and, in `odk/Sources/ODKStub/`, `StubRestores` with
  `ODY_STUB_RESTORE` and its two controls are gone. A `StubBrowser` sends
  its empty restore batch as it is made. Searches 1 and 3.

## Phase 5 · Presentation and sidebar

The [presentation](../../../features/presentation/README.md) and the
[sidebar outline](../../../features/sidebar-outline/README.md) read the
stores. `Features/Presentation/` and `Features/Sidebar/` with their
`macOS/` folders are permanent.

- [x] **39–41 · Replace the presentation source.** `LegacyPresentationSource`,
  `LegacyPaneValues` and `WindowModel.presentedTab`, `paneAvailability` and
  `commitPaneProportions` are gone. Each `WindowScope` builds its
  `WindowPresentation` over `StorePresentationSource`. Searches 2 and 4.
- [x] **26–32, 38, 41 · Move the pane chrome.** `LegacyPaneView`,
  `LegacyPageCard` and `LegacyPaneSurfaces` are gone. `WindowPageArea` in
  `Features/Windows/macOS/` composes each pane, and `StorePaneSurfaces`
  answers `PaneSurfaces` from the window's features. Search 2.
- [x] **41 · Give page hosts and focus their owner.** `ApplicationScope`
  owns `PageHosts` and `PageRouting` feeds its readiness. A `WindowScope`
  gathers the focus blockers from its own features: the command bar, the
  shown dialog, an extension request and the sidebar preview. Search 4
  lists the permanent `pageHosts` readers.
- [x] **39–41 · Replace the sidebar adapters.** `LegacySidebarQueries`,
  `LegacyTabRow`, `LegacySidebarCommands` and `LegacyDrop` are gone. Each
  window has a `WindowSidebar` over `StoreSidebarQueries` and
  `WindowSidebarCommands`, which plans drops through `StoreSidebarCommands`.
  Search 2. Rehearsal: the moves, a split dropped on pinned and on
  Favorites, a tab into a folder.
- [x] **27, 30, 32, 35, 36 · Move the row chrome.** `LegacyRowChrome`,
  `LegacyUnreadBadge`, `LegacyLiveFolderMenu` and `LegacyTabMenu` are gone.
  `StoreRowChrome` answers `SidebarRowChrome`, and `StoreTabMenu`,
  `StoreSelectionMenu` and `StoreLiveFolderMenu` build the menus from
  content, tab and folder IDs. The protocol stays as the rows' seam.
  Search 2.
- [x] **25, 30, 32, 38 · Migrate the remaining sidebar views.** The
  sidebar's frame, header, Space pages, tray, dock and plus menu are in
  `Features/Sidebar/macOS/`, the Space name row, card header, Spaces page,
  deletion prompt and rename dialog in `Features/Spaces/macOS/`, and the
  pinned extension grid in `Features/Extensions/macOS/`. Each takes
  `WindowFeatures`, the window's `WindowSidebar` and the row chrome. None
  names `WindowModel`. `SpacePagesHost` supplies the facts no controller
  owns yet. Its adapter is listed under Phase 6. The swipe between Spaces,
  the dock and the deletion prompt were not driven by pointer. The
  [sidebar rehearsal](../../../features/sidebar-outline/README.md#exercising-it)
  gave the same reports before and after the move.
- [x] **40 · Switch Favorites to the Space's list.** The store-backed
  launch reads `StoreSidebarQueries`, which reports `.space`. The import
  copies a profile's Favorites to each of its Spaces. In the rehearsal a
  tab dropped on the Favorites of one Space did not appear in the other
  Space of the same profile. The legacy adapter goes with brief 41.
- [x] **41 · Move the drag session's owner.** `WindowScope` makes the
  window's `SidebarDrag` and gives it the Library and the window's kind.
  The session stays native and free of records. Search 4 lists its readers.
- [x] **39 · Decide where a join's inverse lives.** Settled by what reads
  it. A drop registers no Undo, so nothing read the inverses composed for
  a join, a replaced pane or a separation, and they were removed with the
  scripted stack. `SidebarReversals.planting` stays as the permanent rule
  for bringing a deleted folder back, since `removeItems` derives none.
  Giving the domain inverses for `join` and `separate` belongs to the work
  that makes a drop undoable.
- [x] **39 · Remove the presentation and sidebar rehearsals.** Both
  rehearsal folders are gone, with `StubPage.describe` and
  `StubPage.setFullscreen` and their controls. The stub keeps
  `exitFullscreen`, which now has nothing to leave. Search 1.

## Phase 6 · Feature migrations

Briefs 25–38 gave each running feature an owner under `Features/` and a
window or application scope. Briefs 39–41 replaced each adapter that
answered a host protocol from the legacy owners with a host over the
window's scope. No file names `WindowModel`, `SidebarStore` or
`SidebarState`. The host protocols stay as the features' seams, and search
5 lists them with their one conformer each.

- [x] **39–41 · Replace the feature assemblies.** `LegacyWindowAssembly` and
  `LegacyApplicationAssembly` are gone. `WindowHosts` builds a window's
  `WindowFeatures` for its `WindowScope`, `ApplicationScope` holds the
  `ApplicationFeatures`, and `ApplicationScope+Profiles.swift` makes the
  settings window's `SettingsClients`. Search 1.
- [x] **41 · Move the window's composition.** `BrowserWindowView` and
  `WindowLayoutController` are in `Features/Windows/macOS/`. The layout
  reads a `WindowLayoutHost`, which `WindowScope` answers. See Phase 7 for
  the controller's split. Not driven by a pointer: the sidebar's hover and
  resize, the swipe between Spaces and the Library's travel.
- [x] **39–41 · Replace the Space records and hosts.** The six files of
  `LegacyBoundary/Spaces/` are gone. `StoreSpaceRecords` writes Spaces
  through the context stores, `StoreSpaceHost` answers the editor and the
  Space commands, and `StoreSpacePagesHost` the Space pages. Rehearsal: a
  new Space, Space to folder and back, a deleted Space.
- [x] **41 · Replace the command handlers.** The five legacy handlers and
  `LegacyWindowSituation` are gone. `WindowCommandHandlers` routes each
  command to its feature, with `StoreTabCommands` and `StoreOutlineCommands`
  for tabs and rows, and `WindowHosts` reports the window's situation to
  `CommandGate`. Rehearsal: 35 menu items reached their responder, were
  enabled and changed stored state.
- [x] **39–41 · Replace the command bar's source and host.**
  `StoreCommandBarSource` lists tabs from the stores and
  `StoreCommandBarHost` fills `CommandActionFacts` from the window's scope.
- [x] **41 · Replace the navigation, switcher, Peek and Little hosts.**
  `StoreNavigationHost`, `StorePageChrome` and `LinkCopying` in
  `Features/Navigation/macOS/`, `StoreSwitcherHost`, `StorePeekHost`,
  and `StoreLittleHost` with `StoreLittleWindowHost` answer them.
  `LittleWindowViewController` is in `Features/LittleOdy/macOS/`. The
  `WindowModel` members the adapters called are gone with it. Rehearsal: a
  link from another app opened a Little window. Compiled and not driven: a
  Little window's Open in closing its undocked developer tools.
- [x] **41 · Replace the request, extension and developer hosts.**
  `WindowFeatures+Requests.swift` gives the layout the shown dialog and
  requests, and `StoreExtensionsHost` and `StoreDeveloperHost` the shown
  profile's browser, the front page and the developer-mode formatter.
- [x] **41 · Replace the profile adapters.** `StoreProfilesHost` lists
  profiles, gathers the deletion facts and removes a profile with its
  context. `SpaceEditing` presents Create Profile. Change Profile and
  Switch Profile have no caller: changing a whole Space's profile is off
  (`StoreSpaceHost.changesProfiles`) until that move is built, and the two
  dialogs are kept for it. Rehearsal: a profile created and deleted.
- [x] **39–40 · Replace the import host.** `StoreImportHost` takes a
  backup and applies the placement to the stores through
  `ImportTranslation`. `SidebarStore.writeImport` and `canImport` are gone.
  Rehearsal: an Arc sidebar into an existing and a new profile, a second
  read, a Chrome fixture, all there after a relaunch (stub).
- [x] **39–41 · Replace the Live Folder and preview hosts.**
  `StoreLiveFolders` writes a folder's rows and choices through its tab
  store and keeps fetched data for the launch, and
  `StoreSidebarPreviewsHost` gives the shown profile, the selected content
  and the sign-in tab. Rehearsal: create, fetch, choices kept over a
  relaunch and a restore (stub).
- [x] **41 · Replace the media and capture hosts.** `StoreMediaHost` finds
  a page's window through the application's windows and `StoreCaptureHost`
  gives the window, the front page, the theme and the download folder.
- [x] **41 · Replace the split, toast and deletion adapters.**
  `StoreSplitPaneActions` performs pane actions and `StoreToastHost` reveals
  a toast's tab. `FolderDeletion` and `SpaceDeletion` are the prompts, and
  `FolderEditing` and `SpaceEditing` delete through the stores. Callers
  present on `ToastCenter`.
- [x] **41 · Retire the store's forwards.** The forwards went with
  `SidebarStore` and `WindowModel`. `ApplicationScope` makes the
  `LinkRouter`, a window's features hold what the forwards reached, and
  `ApplicationDelegate.unattendedRestartFacts()` reads the windows from the
  application scope.
- [x] **39 · Remove the feature and service rehearsals.** Both rehearsal
  folders and `UpdateRehearsalRig` are gone, with the stub's `popup`,
  `video` and `holdDocuments` controls and its reply counters. The command
  enums are no longer `Codable`. Search 1.

## Phase 7 · Switch and retire

Briefs 39–41 built the [store-backed application and windows](../../../features/store-shell/README.md), made
them the launch of every build and removed what the coexistence added.
Their owners under `Features/` are permanent.

- [x] **40 · Remove the launch switch.** `AppEngine.run` starts the
  store-backed assembly in every build and nothing starts the legacy one.
  `ODY_MODEL` is not read. A release build of each product imported a
  legacy directory once, reopened the same generation and left the legacy
  files unchanged. `LaunchRehearsal` in
  `Features/Application/macOS/Rehearsal/` reads the script, profile list,
  fault and recovery variables in debug builds, only for a data directory
  outside Application Support. It goes with the shell rehearsal below.
  Brief 41 removed `LaunchRehearsal` with the shell rehearsal.
- [x] **41 · Remove the legacy assembly.** `LegacyApplicationDelegate`,
  `LegacyWindowController`, `LegacyBrowserWindowView`,
  `WindowModel+LayoutHost` and `LegacyLittleWindowViewController` are gone
  with `WindowModel`, `SidebarStore`, `SidebarState.swift`,
  `SidebarSnapshot.swift` and the `LegacyBoundary/` folder. Searches 1
  and 2.
- [x] **41 · Move the layout controller.** `WindowLayoutController` is in
  `Features/Windows/macOS/`, split into the controller, its sidebar,
  presentation, paging, theme and Space-creation extensions,
  `WindowLayoutHost` and `WindowLayoutPage`. Rehearsal on both engines
  after the move. The sidebar modes, the floating panel and the Library's
  motion were not driven by a pointer.
- [x] **41 · Give the first generation its own path.** `FirstGeneration` in
  `Features/Storage/macOS/` writes a new data directory's first generation
  from domain records. The importer runs only when the directory holds
  `sidebar.json` or `windows.json`. Final run: a new directory opened with
  one generation of origin `firstLaunch`, one Space, one tab and one
  window, and reopened the same generation.
- [x] **40–41 · Remove the legacy default profile.** `SidebarProfile.defaultID`
  is gone. `PreferencesFeature/` reads `BrowserProfile.initialID` from ODK.
- [x] **41 · Move the undo titles.** `UndoStrings` is in
  `Features/Windows/macOS/UndoStrings.swift`. `ArcUndoManager` is gone.
  Search 2.
- [x] **41 · Remove the shell rehearsal.** `Features/Application/macOS/Rehearsal/`,
  `ApplicationDelegate`'s rehearsal start, `ApplicationLaunch.presentsAlerts`
  and `scriptedRecovery`, and the `generation` and `selection` fault points
  are gone. The alerts stay. Search 1. Final run: `ODY_MODEL_REHEARSAL`
  ran no step and wrote no report.

## Phase 8 · Engine optimizer

Briefs 42–44 added the page lifecycle across Core, ODK, the live adapter and
the stub, the coordinator's freeze and discard requests and the
[background policy](../../../features/page-lifecycle/README.md). None of it is
temporary and nothing was retired.

- [x] **42–44 · Keep the driving probe out of the source.** The runs were
  driven by a debug-only probe compiled into scratch builds: two files in
  `Features/Application/macOS/` and one call in `ApplicationDelegate`. It was
  never committed. `rg -n 'P8Probe|ODY_P8' ui odk core scripts` finds
  nothing, and both products build in debug and release without it.
- [x] **42 · Leave no switch for the old behavior.** A discarded page loads
  again on activation and when shown, in every build. The environment
  variable that turned the reload off for the before and after runs existed
  only in a scratch engine build. `rg -n 'getenv' core/browser/page_impl.mm
  core/browser/page_lifecycle.cc` finds nothing.
- [x] **43 · Remove the in-flight request check that did not work.** A check
  through `RenderFrameHostImpl`'s back-forward cache features never reported
  a pending fetch on the live engine and was removed before the first
  commit. The gap is listed in the
  [limits](../../../features/page-lifecycle/README.md#limits).
- [x] **44 · Decide whether to enable the policy by default.** Decided by
  the author on 2026-12-28: on. `OptimizerSettings.isEnabledByDefault` is
  true and is what the model, the runtime and both views read when
  `optimizerEnabled` is not stored. The preference is the switch in
  Settings ▸ General, and a stored choice is kept. Its thresholds stay
  permanent development overrides, not an adapter. Neither the controls nor
  the default added temporary code. The checks that were named for this
  step were not run first, and the
  [decision](../../../features/page-lifecycle/README.md#on-by-default) lists
  them as the default's open risks.

## Phase 9 · Domain modules

Brief 45 reviewed `ui/Sources/OdyDomain` after the legacy owners were gone.
It introduced no code and retired only unused imports.

- [x] **45 · Keep one domain target.** `OdyApplication`, `OdyPersistence`
  and `Ody` each reference every group of the domain, so
  [no split](../../domain-modules/README.md) lets a target depend on less.
  `ui/Package.swift` is unchanged: `swift package describe` shows the same
  three edges into `OdyDomain` and no cycle. The counts are from the
  compiler's index of both products' debug builds.
- [x] **45 · Tidy the imports.** 31 files imported `OdyDomain` without
  referencing it, and 16 files that moved into `OdyApplication` still
  imported it, which the compiler reported on every build. The 47 lines are
  gone from 46 files and no target's dependencies change. The compiler's
  index shows every file referencing the same symbols as before, and a clean
  debug build of `OdyStub` reports 2 warnings where it reported 18. The
  [decision](../../domain-modules/README.md#import-tidy) has the builds, the
  rehearsal on both engines and its limits.
- [x] **45 · Keep the driving probe out of the source.** The rehearsal was
  driven by a debug-only probe compiled into scratch builds: two files in
  `Features/Application/macOS/` and one call in `ApplicationDelegate`. It was
  never committed. `rg -n 'P9Probe|ODY_P9' ui odk core scripts` finds
  nothing, and both products build in debug and release without it.

## Phase 10 · Runtime reliability

Phase 10 released closed windows, surfaced storage failures while browsing
and finished interrupted moves to another profile in the session. None of it
is temporary.

- [x] **R3 · Close the retained window scope.** The Phase 8 baseline, 10 of
  10 closed scopes alive, is 0 of 10 on the stub and on the live engine. The
  [store shell](../../../features/store-shell/README.md#releasing-a-closed-window)
  has the runs and the wiring rule that keeps it so.
- [x] **R2 · Remove the seams nothing read.** `WriteQueue.acknowledged` and
  `StorageCoordinator.changed` are gone. `rg -n 'acknowledged:|\.acknowledged\(' ui/Sources/Ody/Features/Storage`
  finds nothing.
- [x] **R1–R3 · Keep the driving probe and the fault injection out of the
  source.** The runs were driven by a debug-only probe compiled into scratch
  builds: files in `Features/Application/macOS/`, a wrapper around the
  database writers and one-line hooks, each naming `P10`. None was committed.
  `rg -n 'P10|ODY_P10' ui odk core scripts` finds nothing, and both products
  build in debug and release without it.

## Phase 11 · Feature layout

Phase 11 moved the 41 Swift files outside `Features/` into the features
that own them, promoted portable files out of `macOS/` and split two large
files. It changes no behaviour and introduced no temporary code. The
[feature folders](../../feature-folders/README.md#what-stays-under-macos)
decision lists what stays native and why.

- [x] **Retire the 16 code folders and the six root files.**
  `ui/Sources/Ody/` holds `Features/` and `Resources/`.
  `ls ui/Sources/Ody` shows the two, and `find ui/Sources/Ody -type d -empty`
  finds nothing. `PreferencesFeature/` is `Features/Settings/macOS/`,
  `BlockListClient/` is `Features/AdBlocker/`, `AppEngine.swift` is in
  `Features/Application/macOS/` and `MainMenu.swift` is one file for each
  menu in `Features/Commands/macOS/Menus/`. The feature notes name every
  other file where it is now.
- [x] **Keep the manifest lists exact.** `ui/Package.swift` lists each of
  the 278 portable files once in `sharedFeatureSources` and each of the 35
  `macOS/` folders in `nativeFeatureFolders`. A script compared both lists
  with the files on disk and found no unlisted, stale or twice-listed file.
  Portable files import Foundation, OdyDomain, Observation and
  IdentifiedCollections, and three in `LittleOdy/` import CoreGraphics as
  they did before.
- [x] **Promote what was portable.** 14 files left `macOS/` for their
  feature's folder, among them the updates cluster, `LinkRoutingClient`,
  `WindowLibrary` and `UndoStrings`, which is in
  `Features/Archive/UndoStrings.swift` now. Mixed files kept only their
  native binding on the Mac side: the tidy-title rules, the favicon files,
  the sign-in rules behind `RegistrableDomain`, the ad blocker behind
  `BlockListEngine`, the top bar colour sample, state and cache, and the
  status text rule.
- [x] **Carry the comments into the notes.** The 75 comments of the moved
  files are in the feature notes under the member each sat on, named as it
  is now. `rg -n '^\s*//' ui/Sources/Ody` finds one line, an XPath inside
  a string of `GitHubPullRequests.swift`. `ui/Sources/OdyLive/main.swift`
  keeps one comment that Phase 11 did not touch.
- [x] **Keep the driving probe out of the source.** The comparison with
  the commit before the phase was driven by a debug-only probe compiled into
  scratch copies of both trees: two files in `Features/Application/macOS/`
  and one call in `ApplicationDelegate`, each naming `P11`. It was never in
  the working tree. `rg -n 'P11' ui odk core scripts` finds nothing.

`OdyStub` and `OdyLive` build in debug and release. On renamed copies with
their own data directories, the stub and the live engine each gave the same
report before and after the phase: the menu bar item by item with its key,
selector, tag and target, the responder each item reaches from a browser
window and whether it is enabled, the same after five window commands sent
through that chain, the 101 shortcut bindings with their rows, sentences
and search results, the five Settings panes and three states of the
Shortcuts pane as identical images, the bundled resources, the tidy titles
of all 52 hosts, and the sign-in, tracking, text fragment, tile, favicon and
top bar colour rules on fixed inputs. Not reached: real pointer and keyboard
input, a recorded shortcut, a thumbnail the engine made, and menu validation
with a key window, since the copies ran in the background.

## Phase 12 · Architecture check

Phase 12 added `scripts/check_architecture.py` and its pull request
workflow. It changes no behaviour and introduced no temporary code. The
[architecture check](../../../architecture/checks/README.md) lists the
rules, the two exceptions and what still needs a reader.

- [x] **Replace the one-off comparisons.** Phase 11 compared the manifest
  lists with the files by a script that was not kept, and Phase 14 read
  the membership from `swift package describe` by hand. The command does
  both on every pull request, with no file count and no copy of the lists.
- [x] **Fix what it found without a baseline.** `OdyApplication`,
  `OdyPersistence` and `Ody` declare IdentifiedCollections, which four of
  their files import. `LittleFrames.swift` lost an `import CoreGraphics`
  it did not need, and `LittleController.swift` lost its own by writing
  `CGRect()` for `CGRect.zero`. Two imports stay as named exceptions:
  CoreGraphics in `LittleSession.swift` and CryptoKit in
  `BackupManifest.swift`. The check fails when an exception goes stale.
  `scripts/check_architecture.py` prints no violation.
- [x] **Keep the induced violations out of the source.** 45 changes were
  made to a scratch copy of `ui/`, `odk/` and the scripts, and the example
  feature was added to the working tree and removed. Neither the harness
  nor a fixture was committed. `git status` was clean after each, and
  `rg -n 'ReadingList|MediaProbe|OdyExtras' ui odk scripts` finds nothing.

`OdyStub` and `OdyLive` build in debug and release. No app was launched,
since no file changed beyond three dependency declarations, two import
lines and one zero rectangle written as `CGRect()`.

## Phase 13 · Tab owners

Phase 13 moved the tab owners and the page locks into `OdyApplication`
behind `TabPages`. It changes no behaviour and introduced no temporary
code. The [window runtime note](../../../features/window-runtime/README.md#tab-owners)
has the interface and what stays native.

- [x] **Move the owners and keep the lists exact.** `TabOpening`,
  `TabSwitching`, `TabClosing` with their extensions, `TabPages`,
  `PageLocks` and the record edits of `TabEditing` are in
  `sharedFeatureSources`, which lists 287 files. `Ody` builds 504 files in
  the 35 `macOS/` folders. `swift package describe` assigns each of the 791
  to one target, and `swift build --target OdyApplication` builds alone
  with `OdyDomain` as its only dependency.
- [x] **Leave no adapter behind.** `WindowPages` answers `TabPages`
  directly in `WindowPages+TabPages.swift`. No wrapper, forwarding type or
  second copy of an owner was added, and `rg -n 'P13' ui odk core scripts`
  finds nothing.

`OdyStub` and `OdyLive` build in debug and release. A debug-only probe,
compiled into scratch copies of the trees before and after the phase and
never in the working tree, drove renamed copies on their own data
directories and wrote the selection, rows, held pages, kept frames, waiting
navigations, close stack, toasts and the coordinator's index after each
step. The stub gave the same 116 snapshots before and after, and the live
engine the same 113 against a local page server: foreground, background and
routed opens with and without an opener, pages the engine opened, switching
by row, position and Space, splits, closes of each kind with their undo and
reopen, archive and clear, a "Leave site?" that kept a page, a second close
while it asked and a group that closed in part, the sign-in lock of a
pinned tab through unlock, relock and close, two windows handing a page
over with a waiting address, a page that ended by itself in both, and a
window closed and reopened. A relaunch on the same data then gave the same
four snapshots in each product. Not reached: real pointer and keyboard
input; on the live engine a "Leave site?" that stays, since Chromium shows
it only after a click in the page, so the live run saw the page's
`beforeunload` handler run and the close go ahead; a launch that restores
its windows through AppKit, which the copies had turned off.

## Phase 13B · Portable feature rules

Phase 13B moved the split edits, the automatic archive and two tab rules
into `OdyApplication`. It changes no behaviour and introduced no temporary
code. The [feature folders](../../feature-folders/README.md) decision has
the table of what moved and what stayed native.

- [x] **Move the rules and keep the lists exact.** `SplitEditing` with its
  extension, `AutoArchive` with `AutoArchiveHost`, `TabDuplication` and
  `SavedAddresses` are in `sharedFeatureSources`, which lists 293 files.
  `Ody` builds 502 files in the 35 `macOS/` folders. `swift package
  describe` assigns each of the 795 to one target, and `swift build --target
  OdyApplication` builds alone with `OdyDomain` as its only dependency. Of
  the native files, 51 import ODK and neither AppKit nor SwiftUI, where 52
  did.
- [x] **Add no second owner.** `WindowPages` answers the two new `TabPages`
  operations in `WindowPages+TabPages.swift`, and `StoreAutoArchiveHost` is
  the only new native type. `WindowCoordinator` still holds every page and
  delivers its events. `rg -n 'P13B' ui odk core scripts` finds nothing.
- [x] **Record what was left.** `SiteSettingsController` stays native, with
  the reason in the [navigation note](../../../features/navigation/README.md).
  `SplitEditing.replace(_:with:taking:after:)` moved unchanged and has no
  caller.

`OdyStub` and `OdyLive` build in debug and release. The probe of Phase 13,
rewritten for these owners and again compiled only into scratch copies of
the trees before and after, wrote the selection, rows, held pages, waiting
navigations, archive, toasts and the coordinator's index after each step.
The stub gave the same 143 snapshots before and after, and the live engine
the same 141 against a local page server:

- **Splits.** Which tabs may join, joins up to the limit of four, the pane
  commands, flip, name and icon, duplicate, separate, the empty pane the
  command bar fills, and the copy a pinned tab or a Favorite leaves behind:
  at its address, away from it, with an address still loading, without a
  page, and held by a second window that had navigated it.
- **Automatic archive.** Sweeps at seven ages against the 12 and 24 hour
  thresholds, a tab shown in another window, a resting tab against one with
  a page, splits, pinned tabs and Favorites, frozen storage, and the Little
  window idle rule with one and two tabs and a changed threshold.
- **Tab rules.** Duplicate of a selected, unselected, resting, picked,
  split, pinned and Favorite tab, at and away from its saved address, Reset
  and Reset All Pinned with their enablement, Keep Current Address and Set
  Address, each again on a page a second window holds.

A relaunch on each run's data gave the same three snapshots in each
product, counted above. The live copies ran with `--mute-audio`, under which
the engine reports no page as audible, so the automatic archive ran once
more without the flag on a page playing a tone too quiet to hear: the
Little window stayed while the page was audible and was archived once it
was not, the same 29 snapshots before and after.

Not reached: real pointer and keyboard input. Stub only: a "Leave site?"
that keeps a page through a sweep, a busy page, and a Little window kept by
its camera or microphone. The live engine shows the dialog only after a
click in the page, and the copies had no camera. Not reached in either
product: the two sweep timers, which the probe called in their place, and a
launch that restores its windows through AppKit.

## Phase 14 · Feature targets

Phase 14 moved the identifiers into `OdyIdentity` and built the shared
files of ten leaf features as targets of their own. It changes no behaviour
and introduced no temporary code. The
[domain modules](../../domain-modules/README.md#phase-14--identities-and-feature-targets)
decision has the measurements, the features that stay and what it costs.

- [x] **Move the identifiers and keep the lists exact.** The four files of
  `OdyDomain/Identity/` are `Sources/OdyIdentity/`, unchanged.
  `sharedFeatureSources` still lists 293 files, of which 250 build into
  `OdyApplication` and 43 into the targets of `featureModules`. `Ody`
  builds 502 files in the 35 `macOS/` folders. `swift package describe`
  assigns each of the 857 to one target, and each new target builds alone
  with `swift build --target`.
- [x] **Add no adapter, re-export or copy.** 372 files changed by import
  lines alone. No type was duplicated, wrapped or made `public`, and no
  module is re-exported. `rg -n '@_exported|P14' ui odk core scripts` finds
  nothing.
- [x] **Record what was left.** Peek, LittleOdy, Navigation and Developer
  stay with Commands. Themes and Toasts stay, and no theme values target
  was added. 13 imports that were unused before the phase are listed in
  the decision and left as they were.

`OdyStub` and `OdyLive` build in debug and release. A debug-only probe,
compiled only into scratch copies of the trees before and after, gave the
same 1,034 rule rows and the same 20 steps in renamed copies of both
products, and each side reopened the other's saved data with the same
identifiers. Not reached: real pointer and keyboard input, and a launch
that restores its windows through AppKit.

## All phases · Rehearsal code

The scripts ran until the last regression of brief 41 and were removed
after it.

- [x] **39 · Remove the launch and script paths.** `CandidateConfiguration`,
  `ODY_MODEL=candidate`, `ODY_MODEL_REHEARSAL`, every rehearsal folder and
  the scripted answers and delays of `QuitDownloadsPrompt` and
  `QuitFailurePrompt` are gone. The prompts and `ODY_DATA_DIRECTORY`
  isolation stay. Search 1 and the final run.
- [x] **39 · Disconnect fault injection.** `AppEngine.engineControl`,
  `StubControls` and its callers in `StubBrowserApplication` and `StubPage`
  are gone: the open-page registry, the counters, forced refusals and held
  creations. The stub keeps its page lifecycle, its leave check with the
  page's own "Ask before closing" switch, and cancellation. Search 1.
- [x] **39 · Review reporting helpers.** Removed with their last reader:
  `RuntimeSnapshot`, `WindowCoordinator+Violations.swift`, the attempt,
  leave-check and failure history in `QuitCoordinator`, the storage status
  and queue metrics, the focus journal and the report fields of
  `StorageLaunch`. None was read outside the scripts. `ui/Package.swift`
  lists the remaining sources.

## Kept on purpose

The importer is kept for a while, not for good. Its
[removal plan](../importer-removal/README.md) lists what goes and when.

| Code | Owner | Why |
| --- | --- | --- |
| The reader of `sidebar.json` and `windows.json` with its `Legacy` records, plan, audit and recovery choices | `Features/LegacyImport/macOS/` | A release can still meet a data directory of an earlier version. |
| `ApplicationDatabase+LegacyImport.swift`, `LegacyImportRecords.swift` | `ui/Sources/OdyPersistence/Application/` | The import's mapping, attributes and accounting are rows of the generation it wrote. |
| The schema migrations of both databases | `ui/Sources/OdyPersistence/Schema/` | Each stored version opens. |
| Backups, Restore Data and the refused launch's alert | `Features/Storage/` and `Features/Storage/macOS/` | Supported recovery. |
| The `OA_` forms of the environment variables, the `Oa` data directory and the preferences taken over from `org.oa.Oa` | `AppEngine` | Installs from before the rename. |
| `ChangeProfileDialog`, `SwitchProfileDialog` | `Features/Profiles/macOS/` | No caller until a whole Space can change profile. |
| The host protocols and `SidebarRowChrome` | Each feature | The seam between a feature's portable rules and the window. One conformer each. |

## Final check · Brief 41

Run from the repository root on the final source.

```sh
rg -n 'LegacyBoundary|Candidate(Model|Window|Configuration|Storage)|Rehearsal|MODEL_REHEARSAL|StubControls|engineControl' ui odk
rg -n 'LegacyPageRouting|PeekArchiveCapture|LegacyLibraryHost|ArcUndoManager|WindowModel|Sidebar(Store|State|Persistence)' ui/Sources
rg -n 'FaultProbe|STORAGE_(FAULT|PROFILES)|STUB_RESTORE|StubRestores|restoreMatcher|storageCapture|blocksProfileDeletion|LegacyRestoreData' ui odk
rg -n 'pageHosts|sidebarDrag|rowChrome|paneSurfaces|presentedTab\b|paneAvailability|commitPaneProportions' ui/Sources
rg -n 'SpacePagesHost|PageChrome|SplitPaneActions|LittleWindowHost|ToastHost|SettingsClients|CommandActionFacts' ui/Sources
```

| Search | Result |
| --- | --- |
| 1 | Nothing. |
| 2 | Nothing. |
| 3 | Nothing. |
| 4 | 49 lines, all permanent: `pageHosts` on `ApplicationScope` and the page host views, `sidebarDrag` on `WindowScope` and the sidebar views that read it, `rowChrome` and `paneSurfaces` as the two view seams. `presentedTab`, `paneAvailability` and `commitPaneProportions` do not occur. |
| 5 | 40 lines, all permanent: each host protocol, its `Store…` conformer and the views that take it. |

`OdyStub` and `OdyLive` build in debug and release. On isolated copies the
rehearsal covered upgrade, restore, relaunch, multi-window handoff, close
and a cancelled quit before the driver was removed, and the final run
covered first launch, upgrade, a kill and relaunch, a refused launch and
the retired variables on the final source. The
[store-backed application](../../../features/store-shell/README.md#limits) note lists what neither reached.
