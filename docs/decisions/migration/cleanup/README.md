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

- [ ] **15 · Replace the one-time seed.** In `LegacyBoundary/`,
  `LegacyContextConverter`, `LegacyContextBuilder`, `LegacyTabConverter` and
  `LegacyWindowChoice` build records from the sidebar, windows and session
  links. Move the needed mappings, `DerivedIdentifier`, `LegacyConversionIssue`
  reporting and `LegacyConversionAudit` checks into the versioned importer.
  Retire the parallel conversion, `LegacyConversion` and
  `LegacyConvertedRecords` once two imports of
  the same fixture give stable IDs, no duplicates and an account of every
  source record. Keep supported import and recovery readers.
- [ ] **22–24, 27, 41 · Consolidate close and undo.** The legacy
  `ClosedGroup` and `ArcUndoManager` still serve window commands.
  `LegacyBoundary/Candidate/Rehearsal/CandidateRehearsal+Steps.swift` is the
  only caller of `ClosedTabs.record` for runtime close results. Route real
  commands through the settled result and `WindowUndoRegistrar` before
  removing the scripted call and old registrations. Check that Undo and
  Reopen consume a split once, in either order, and a cancelled close
  creates no entry. Retain the result handling in `Features/Archive/`.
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

- [ ] **16–18 · Replace the legacy save path.** Follow
  `ApplicationDelegate.makeQuit()` through `SidebarStore.flush()` and
  `freeze()`, `SidebarPersistence` and `SharedWindowsFeature/SessionRestorationClient`.
  Move final capture and durable writes to the storage owner. Remove
  `LegacyBoundary/Runtime/PeekArchiveCapture.swift` and the delegate's
  Peek rollback once an abandoned quit leaves no new Archive row for an
  open Peek. Exercise a failed final write, retry, Keep Browsing and
  relaunch. Keep failure reporting and advance saved state only on success.
- [ ] **18 · Replace the in-memory closed-window list.** In
  `Features/Windows/`, `WindowCoordinator.closedWindows`, `heldAtClose`
  and `ClosedWindowRecord` currently record what a regular window held.
  Give durable recovery the window's membership and selection. Reconcile
  pages handed between two closing windows before retiring the temporary
  list. Reopen both without duplicating a page or restoring private data.
- [ ] **19–21, 41 · Replace the legacy host.** Move readers of the
  `pages`, `peeks` and `browsers` projections built by
  `WindowModel.runtimeChanged()` to scoped presentation state and native hosts. Move runtime injection,
  registration and close requests off `SidebarStore.runtime`. Remove the
  old `WindowModel` conformance to `WindowHost` once the replacement delivers
  events and handles page movement. Verify independent selection and partial
  split handoff with one consumer per page.
- [ ] **19–21, 30 · Move the waiting navigation.** `WindowModel.queuedNavigations`
  and `LegacyBoundary/Runtime/QueuedNavigation.swift` keep an address entered
  before a tab's page reaches the window, and `created`, `took` and `missed`
  consume it. Give it to the navigation owner with the request it waits on,
  then remove the type and the selection observers' call that drops it.
  Verify with held creations that the newest of two windows' addresses loads
  whichever window gets the page, and that an address entered during a quit's
  leave check loads once after Keep Browsing and not on a later transfer.
- [ ] **19–24, 39 · Remove identity shortcuts.** Replace `WindowStyle.kind`,
  `WindowModel.key(for:)`, `holder(of:)` and `membership()` conversions that
  treat a legacy tab UUID as a content ID. Pass the actual context and
  embedded content ID. Once `WindowModel` and `SidebarStore` stop inferring
  context, retire the content-only `ContentIndex.key(of:)` and its
  `contexts` lookup. Keep the page-ID lookup. Verify a split with distinct
  tab and pane IDs across a move and restore.
- [ ] **30–32, 36 · Transfer page callbacks.** Replace
  `LegacyBoundary/Runtime/LegacyPageRouting.swift` and its delegate install
  call as navigation, dialogs, DevTools and media acquire their owners.
  Check the `ODKEngine` hooks for page start, interception and teardown.
  Preserve synchronous navigation decisions, readiness, URL lock cleanup,
  picture-in-picture and a single reply from the current holder after a move.

## Both phases · Rehearsal code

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
rg -n 'LegacyBoundary|Candidate(Model|Window|Configuration)|Rehearsal|MODEL_REHEARSAL|StubControls|engineControl' ui odk
rg -n 'LegacyPageRouting|PeekArchiveCapture|LibraryWindowHost|ArcUndoManager|WindowModel|Sidebar(Store|State)' ui/Sources
```

Review each hit, including package entries and retained readers. Build
`OdyStub` and `OdyLive` in debug and release. On isolated copies verify
upgrade, rollback, relaunch, multi-window handoff, close and cancelled quit.
Update the feature notes and link the cleanup PRs here.
