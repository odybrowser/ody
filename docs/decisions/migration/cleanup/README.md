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
  `LegacyLibraryHost.reader` in `LegacyBoundary/Library/`. Replace the
  optional `archive` argument,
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
  stay for the boundary adapters listed under Phases 5 and 6. Briefs 25–38
  gave the toolbar, Peek, Little Ody, dialogs and the sidebar pages their
  feature owners, so no file under `Features/` reads a projection.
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
  Briefs 31, 32 and 36 moved what the callbacks reach: requests are keyed by
  page in `PageRequestCenter`, DevTools follow their page in
  `DevToolsWindowController` and picture-in-picture events go to
  `PictureInPicture`. The file still installs the hooks, and the navigation
  policy and the Back rule still ask `WindowModel`. Brief 41 removes it.

## Phase 4 · Storage and migration

The [storage candidate](../../../features/storage/README.md) writes its own
directory beside the legacy JSON, which stays the production writer until
brief 40. Keep `OdyPersistence`, the stores and coordinator in
`Features/Storage/`, session matching in `Features/Sessions/` and transfers
in `Features/Transfers/`.

- [ ] **39–41 · Give storage its permanent assembly.** Brief 39 moved the
  assembly to `Features/Storage/macOS/` as `BrowserStorage`, its launch and
  Restore Data extensions and `StorageLaunch`. `ApplicationLaunch` opens it
  before any window in the store-backed launch and refuses with an alert.
  `CandidateModel.make` still wires the same type for the legacy launch's
  shadow candidate. Remove that caller and the `StorageLaunch.report.json`
  write with the candidate. Verify a normal launch opens one generation,
  imports once and never falls back to JSON after a selection exists.
- [ ] **40–41 · Remove the legacy window's storage hooks.** `SidebarStore`
  carries `restoreMatcher`, `storageCapture` and `blocksProfileDeletion`.
  `WindowModel.ensureBrowser` registers a window with the matcher,
  `receive(_:in:)` asks it before the old session mapping and `created`
  reports an on-demand page through `fallback`. `CandidateModel.make` sets
  all three. Let the window owner call `SessionReconciler` and the stores
  directly, then delete the hooks and the old mapping branch. Verify each
  restored page binds once, a claim on a per-window copy is no longer
  refused and a profile with an unfinished transfer cannot be deleted.
- [ ] **40–41 · Give Restore Data one source.** `LegacyApplicationDelegate.restoreData`
  chooses between `BrowserStorage.restoreData` and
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
  focused pane. Briefs 26, 30, 32 and 38 moved the parts: the top bar,
  the toolbar, find, the toast slot and the developer toolbar take their
  owners from `WindowFeatures`. The two views still compose them and read
  the pane's page, placeholder and theme from `WindowModel`. Brief 41
  replaces them with the window's assembly.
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
  view, and the protocol with its last member. Brief 38 moved the tab menu
  to `LegacyBoundary/Sidebar/LegacyTabMenu.swift`: its actions address
  legacy records by UUID across a multi-selection, which no command covers
  yet. Give `SidebarCommand` those actions, then build the menu in
  `Features/Sidebar/macOS/`.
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

## Phase 6 · Feature migrations

Briefs 25–38 gave each running feature an owner under `Features/` and a
window or application scope: `WindowFeatures` in `Features/Windows/macOS/`
and `ApplicationFeatures` in `Features/Application/macOS/`. No file under
`Features/` names `WindowModel`, `SidebarStore` or `SidebarState`. Outside
`LegacyBoundary/` the three owners are named only by themselves,
`SidebarSnapshot.swift`, `SidebarPersistence.swift`, `ApplicationDelegate`,
`BrowserWindowController` and `App/WindowLayoutController.swift`. The
adapters below answer the features' host protocols from the legacy owners.
Each goes when its replacement reads the stores. The
[feature owners](../../../features/feature-owners/README.md) note lists what
each rehearsal showed.

- [ ] **39–41 · Replace the feature assemblies.**
  `LegacyBoundary/Assembly/LegacyWindowAssembly.swift` builds a window's
  `WindowFeatures` and attaches every host below to `WindowModel`.
  `LegacyApplicationAssembly.swift` does the same for `ApplicationFeatures`,
  which `SidebarStore.features` holds, and makes the settings window's
  `SettingsClients`. Build both scopes in normal window and application
  assembly over the stores. Keep the two scope types. Verify a launch makes
  one scope per window and a closed window's hosts end with it.
- [ ] **41 · Move the window's composition.**
  `LegacyBoundary/Assembly/BrowserWindowView.swift` lays out the sidebar,
  page area, Peek, dialogs and toasts from `WindowModel`.
  `App/WindowLayoutController.swift` is the window's content view controller
  and reads the sidebar's mode and width, the Library, the shown Space and
  the overlays from it. Both stay until those facts have a window record
  and presentation queries, since the layout's pager writes the Space
  selection and the sidebar mode that the legacy window record saves. Give
  the layout a `WindowFeatures` and a window presentation, then move both
  to `Features/Windows/macOS/`. Verify the sidebar's lock, hover and resize,
  the swipe between Spaces and the Library's travel.
- [ ] **39–41 · Replace the Space records and hosts.** `LegacySpaceRecords`,
  `LegacySpaceHost`, `LegacySpacePagesHost`, `SidebarSpace+Theme`,
  `SpaceMenu+Legacy` and `WindowModel+Theme` in `LegacyBoundary/Spaces/`
  answer `SpaceRecords`, `SpaceEditorHost` and `SpacePagesHost`. Write
  Spaces through the context stores and read the shown Space, the Library
  and the reveal state from the window presentation. Verify a theme edit
  with Undo and Redo, a new Space with its profile and a card's rows.
- [ ] **41 · Replace the command handlers.** `LegacyCommandHandlers`,
  `LegacyTabCommands`, `LegacyOutlineCommands`, `LegacyLibraryCommands` and
  `LegacyPageCommands` in `LegacyBoundary/Commands/` perform the commands no
  controller takes yet, and `LegacyWindowSituation` reports the window's
  kind to `CommandGate`. Move each case to its feature's controller. Verify
  every command's state and target in a regular, Little and private window.
- [ ] **39–41 · Replace the command bar's source and host.**
  `LegacyCommandBarSource` and `LegacyCommandBarHost` in
  `LegacyBoundary/CommandBar/` list tabs and fill `CommandActionFacts` from
  the legacy state. Use `StoreCommandBarSource` and take the facts from the
  presentation and the tab store. Verify the rows for an empty bar, a query
  and a command, and that picks stay per profile.
- [ ] **41 · Replace the navigation, switcher, Peek and Little hosts.**
  `LegacyNavigationHost`, `LegacyPageChrome`, `WindowModel+AddressLabel` and
  `WindowModel+Pasteboard` in `LegacyBoundary/Navigation/`,
  `LegacyBoundary/Switcher/LegacySwitcherHost.swift`, `LegacyPeekHost` and
  `WindowModel+PeekSource` in `LegacyBoundary/Peek/`, and `LegacyLittleHost`,
  `LegacyLittleWindowHost`, `LittleBrowserState`, `LittleWindowViewController`
  and the two `WindowModel` extensions in `LegacyBoundary/LittleOdy/` supply
  the front page, the address, the copy actions and each feature's legacy
  entry points. Answer them from the window presentation, the runtime and
  the tab store. `WindowModel` keeps `peek(_:from:)`, `expandPeek(_:as:)`,
  `closePeek`, `reopenPeek`, `perform(_:in:anchored:ending:)`,
  `returnToOpener(fromPage:)`, `closeSwitcherItem` and `copyCurrentURLs`
  for them. Verify Back to the opener, a Peek's expansion into a split, a
  Little window's move to a Space and the switcher's close.
- [ ] **41 · Replace the request, extension and developer hosts.**
  `LegacyBoundary/Dialogs/WindowModel+Requests.swift` forwards the shown
  dialog and requests for the layout and the reports.
  `LegacyBoundary/Extensions/LegacyExtensionsHost.swift` and
  `LegacyBoundary/Developer/LegacyDeveloperHost.swift` give the shown
  profile's browser, the front page and the developer-mode formatter. Read
  them from the presentation and the runtime. Verify a request follows its
  page to another window and is answered once, and DevTools close with
  their page.
- [ ] **41 · Replace the profile adapters.** `LegacyProfileQueries`,
  `LegacyProfilesHost` and `LegacyProfileDialogs` in
  `LegacyBoundary/Profiles/` list profiles, gather the deletion facts,
  remove a profile and present the create, change and switch dialogs over
  `WindowModel`. Give the application scope a profile directory over the
  stores and let `SpaceCommands` present the dialogs. Verify a profile in
  use, importing or in a pending move is kept, and a Space's profile change
  asks once.
- [ ] **39–40 · Replace the import host.**
  `LegacyBoundary/BrowserImport/LegacyImportHost.swift` stages a
  `SidebarState` from an `ImportPlacement`, writes it through
  `SidebarPersistence` and adopts it. `ImportTranslation` already turns the
  same placement into `TabEdit`s per context. Apply those at activation and
  delete the host with `SidebarStore.writeImport` and `canImport`. Verify an
  import into two profiles, a second import of the same source and a crash
  between reserving a profile and committing.
- [ ] **39–41 · Replace the Live Folder and preview hosts.**
  `LegacyLiveFolderHost` and `SidebarState+LiveFolders` in
  `LegacyBoundary/LiveFolders/` read the saved folder and apply a row plan
  to the legacy tree. `LegacyBoundary/SidebarPreviews/LegacySidebarPreviewsHost.swift`
  gives the shown profile, the selected tab and the sign-in tab's open and
  close. `WindowModel` keeps `openSaved`, `openSignInTab`, `closeSignInTab`
  and `isOpen` for it. Write the folder's rows through the tab store and
  read the rest from the presentation. Verify a refresh held across a
  profile change lands in the profile it started for.
- [ ] **41 · Replace the media and capture hosts.**
  `LegacyBoundary/Media/LegacyMediaHost.swift` finds a page's window, its
  presentation and its site block across `store.windows`.
  `LegacyBoundary/Capture/LegacyCaptureHost.swift` gives the window, the
  front page, the theme and the download folder. Use the runtime's page
  registry and the window presentation. Verify picture-in-picture starts
  when its page leaves the front and a capture ends on a tab change.
- [ ] **41 · Replace the split, toast and deletion adapters.**
  `LegacySplitPaneActions` and `SidebarState+SplitViews` in
  `LegacyBoundary/Presentation/`, `LegacyBoundary/Toasts/LegacyToastHost.swift`
  and `LegacyDeletion` in `LegacyBoundary/Sidebar/` perform pane actions,
  reveal a toast's tab and delete a folder or Space through `WindowModel`.
  `WindowModel.present(_:at:)` and `dismissToast()` forward to
  `ToastCenter`. Route pane actions through `SidebarCommands`, give the
  toast host the presentation and let callers present on `ToastCenter`.
  Verify a toast over the focused pane and its Undo.
- [ ] **41 · Retire the store's forwards.** `SidebarStore.linkRouter`
  delegates to `Features/LinkRouting/LinkRouter`, `WindowModel.focus`,
  `peekTransition`, `theme` and `previewPreferences` forward to the window's
  features, and `ApplicationDelegate.unattendedRestartFacts()` gathers the
  restart policy's facts from the windows. Read each from its scope.
- [ ] **39 · Remove the feature and service rehearsals.**
  `LegacyBoundary/Features/Rehearsal/` and `LegacyBoundary/Services/Rehearsal/`
  hold the steps and reports, with `UpdateRehearsalRig` standing in for the
  updater. In `odk/Sources/ODKStub/`, the `popup`, `video` and
  `holdDocuments` controls and the reply counters serve them. The command
  enums are `Codable` for the scripts. Remove them with the script paths
  below.

## Phase 7 · Switch and retire

Brief 39 built the [store-backed application and
windows](../../../features/store-shell/README.md) beside the legacy
assembly. Both compile. A standard launch still starts the legacy one, and
the store-backed one runs only in a disposable debug launch. Its owners
under `Features/` are permanent. The entries below are what the coexistence
added.

The rehearsals of brief 40 need the drivers and the fault probe, so the
entries above marked for brief 39 that remove rehearsal code, fault
injection and the stub's controls are done with brief 41, after the
activation rehearsals have run and their results are in the feature notes.

- [x] **40 · Remove the launch switch.** `AppEngine.run` starts the
  store-backed assembly in every build and nothing starts the legacy one.
  `ODY_MODEL` is not read. A release build of each product imported a
  legacy directory once, reopened the same generation and left the legacy
  files unchanged. `LaunchRehearsal` in
  `Features/Application/macOS/Rehearsal/` reads the script, profile list,
  fault and recovery variables in debug builds, only for a data directory
  outside Application Support. It goes with the shell rehearsal below.
- [ ] **41 · Remove the legacy assembly.** `LegacyApplicationDelegate`,
  `LegacyWindowController`, `LegacyBrowserWindowView` and
  `WindowModel+LayoutHost` in `LegacyBoundary/Assembly/`, and
  `LegacyLittleWindowViewController` in `LegacyBoundary/LittleOdy/`, are the
  earlier delegate, controller and views under new names. `ApplicationDelegate`,
  `BrowserWindowController`, `BrowserWindowView` and
  `LittleWindowViewController` under `Features/` replace them. Remove them
  with `WindowModel`. Verify nothing outside `LegacyBoundary/` names them.
- [ ] **41 · Move the layout controller.** `App/WindowLayoutController.swift`
  reads `WindowLayoutHost`, which `WindowModel` and
  `Features/Windows/macOS/WindowLayoutHost.swift` both answer. Once the
  legacy conformance is gone, move the controller into
  `Features/Windows/macOS/` and split it by responsibility. Verify the
  sidebar modes, the floating panel and the Library's motion on both
  engines.
- [ ] **41 · Give the first generation its own path.**
  `Features/Storage/macOS/BrowserStorage+Launch.swift` makes a new data
  directory's first generation by running `LegacyImporter` over
  `SidebarState.initial()`. Replace that with a seed written from domain
  records. Keep the importer for directories that hold legacy files. Verify
  a new directory opens with one Space, one profile and no legacy file
  read.
- [ ] **40–41 · Remove the legacy default profile.** The store-backed
  owners read `BrowserProfile.initialID` from ODK. `PreferencesFeature/`
  still reads `SidebarProfile.defaultID`, which is the same value. Point it
  at the ODK constant when `SidebarState.swift` goes.
- [ ] **41 · Move the undo titles.** The store-backed owners use
  `UndoStrings`, declared beside `ArcUndoManager` in
  `Features/Windows/macOS/ArcUndoManager.swift`. Keep the titles with
  `WindowUndoRegistrar` and remove the manager with its last legacy caller.
- [ ] **41 · Remove the shell rehearsal.** `ShellStep`, `ShellRehearsal`,
  its extensions, `ShellReport` and `LaunchRehearsal` in
  `Features/Application/macOS/Rehearsal/`, `ApplicationDelegate`'s
  rehearsal start, `ApplicationLaunch.presentsAlerts` and
  `scriptedRecovery`, and the `generation` and `selection` fault points in
  `ui/Sources/OdyPersistence/Generations/` exist for scripted runs. Remove them once the final regression has run and its results are
  in the feature note. Keep the alerts. Verify `ODY_MODEL_REHEARSAL` runs
  no step and writes no report.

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
rg -n 'LegacyPageRouting|PeekArchiveCapture|LegacyLibraryHost|ArcUndoManager|WindowModel|Sidebar(Store|State|Persistence)' ui/Sources
rg -n 'FaultProbe|STORAGE_(FAULT|PROFILES)|STUB_RESTORE|StubRestores|restoreMatcher|storageCapture|blocksProfileDeletion|LegacyRestoreData' ui odk
rg -n 'pageHosts|sidebarDrag|rowChrome|paneSurfaces|presentedTab\b|paneAvailability|commitPaneProportions' ui/Sources
rg -n 'SpacePagesHost|PageChrome|SplitPaneActions|LittleWindowHost|ToastHost|SettingsClients|CommandActionFacts' ui/Sources
```

Review each hit, including package entries and retained readers. Build
`OdyStub` and `OdyLive` in debug and release. On isolated copies verify
upgrade, rollback, relaunch, multi-window handoff, close and cancelled quit.
Update the feature notes and link the cleanup PRs here.
