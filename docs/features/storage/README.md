# Durable storage

[Persistence and recovery](../../programming/persistence/README.md)
traces a write from commit to disk. This note covers the files, launch
rules, legacy import and recovery evidence.

This is where Ody keeps its Spaces, tabs, folders, Archive and windows. Every
launch opens it, and the [stores](../tab-model/README.md) are its only writers.
`sidebar.json`, `windows.json` and the session mapping of earlier versions are
read once, by the [import](#importing-the-legacy-files), and never written.

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/OdyPersistence` | `OdyPersistence` | The SQLite schemas, the context and application databases, generations, their selection, backups and Restore. The only target that imports GRDB. |
| `ui/Sources/Ody/Features/Storage` | `OdyApplication` | `StorageCoordinator`, `WriteQueue` and its policy, the application records and store, `ClosedWindows`, backup retention and the Restore Data source. |
| `ui/Sources/Ody/Features/Storage/macOS` | `Ody` | The Restore Data window and the alert of a launch that was refused. |
| `ui/Sources/Ody/Features/Sessions` | `OdyApplication` | `SessionReconciler` and its claims. |
| `ui/Sources/Ody/Features/Transfers` | `OdyApplication` | `TabTransfers`, the cross-profile move. |
| `ui/Sources/Ody/Features/LegacyImport/macOS` | `Ody` | The versioned import of the legacy files, with its reader, plan, audit and the recovery choices of a refused import. |
| `ui/Sources/Ody/Features/Storage/macOS` | `Ody` | `BrowserStorage`, which opens the storage at launch for the [application](../store-shell/README.md), and `FirstGeneration`. |

GRDB is pinned to an exact version in `ui/Package.swift`.

## Files

Everything is under `Storage/` in the data directory.

| Path | Holds |
| --- | --- |
| `selection.json` | The generation in use. Written last, by an atomic replace. |
| `generations/<id>/manifest.json` | The generation's origin (`legacyImport`, `firstLaunch` or `restore`), its parent and the backup it came from. |
| `generations/<id>/application.sqlite` | The ordered Space references, each window with its kind, shown Space and selection by Space, the closed windows, the last Space, the session generation and the import's records. |
| `generations/<id>/contexts/<profile>.sqlite` | One regular context: Spaces, windows, folders, tabs with their contents in order, membership, Archive and transfer records. |
| `generations/.superseded-<id>/` | A [superseded generation](#superseded-generations) set aside for removal. A later launch deletes it or puts it back. |
| `staging/` | A generation being written. Moved into `generations/` whole, or discarded. |
| `backups/<UTC time>-<id>/` | A manifest with each file's size, digest, revision and row counts, and a copy of every database. |
| `backups/<UTC time>-<id>/pin.json` | Only in a backup that stands for a removed generation: that generation's id and the content digest of each database. Rotation never removes a backup that has one. |

Each database carries an `application_id` of its kind, a `user_version` and
GRDB's migration list, runs with a rollback journal and `synchronous = FULL`,
and stores its revision in its `meta` table inside the same transaction as the
rows. Database directories are `0700` and database files `0600`. A private
context has no file:
`StorageCoordinator` journals no change of an incognito store, `ClosedWindows`
records no private window, and transfers refuse a private endpoint.

An earlier generation is never rewritten. One is deleted only as a proven
duplicate of a pinned backup, as [Superseded generations](#superseded-generations)
describes.

## Writing

`TabStore` and `ApplicationStore` hand each committed change to the
coordinator, which queues it for that database's `WriteQueue`. A batch is one
revision's mutations and is written in one transaction.

| Rule | How |
| --- | --- |
| Order | One queue per database, drained from the head. A failed batch stays at the head. |
| Coalescing | Only a batch that replaces whole values merges with the one before it: a tab's own fields in a context, a window's saved selection and the last Space in the application database. It waits 500 ms, at most 2 s. A structural batch is written at once. |
| Failure | The transaction rolls back, the durable revision does not move, and the batch is retried after 1 s, doubling to 30 s. `flush()` retries at once and answers whether everything is on disk. |
| Backpressure | At 256 waiting batches a commit that would change records is rejected with `storageBacklog`. Nothing is dropped. A Space order the application queue cannot take stays in memory and is recorded when the queue drains or at the next `flush()`; until then the storage is not saved. |
| Acknowledgement | `durableRevision` advances after the commit returns, to the last revision of the batch. |

`StorageCoordinator.freeze()` stops writes for a quit that has saved. After a
Restore the coordinator is superseded: this launch's records belong to the
generation that was replaced, so every further commit is rejected with
`storageSuperseded` until the relaunch. The application store refuses every
edit as well, also one that only replaces a value, so a closed window is not
reopened into a store that would drop the write.

### When writing keeps failing

Before Phase 10 a failed write was visible only at quit: `WriteQueue.failure`
had no reader while browsing, and the 61 places that commit with `try?` drop a
`storageBacklog` rejection like any other. `StorageHealth` is now the one
owner of that state. The coordinator feeds it from every queue's change and
from every refused commit, and nothing else writes to it.

| Situation | What the person sees | When it ends |
| --- | --- | --- |
| A write fails and its retry succeeds | Nothing | — |
| The same batch fails three times in a row, about 3 s (`WritePolicy.sustainedFailures`) | One sheet on the key window: Ody can't save your tabs and windows, the latest changes aren't on disk yet, check the free disk space. Try Again or Keep Browsing. Edits are still accepted and queued. | The sheet closes by itself when every queue has drained. |
| An edit is refused because a queue is full | A sheet saying that change wasn't made, once. A later refused edit in the same failure plays the alert sound and opens nothing. | Edits are admitted again when the queues drain. The sheet stays until answered: it reports something that happened. |
| A move to another profile is refused before its decision because a write failed or a queue is full, the check at `prepare` included | The same sheet. The tab stays where it was. | The same. |

Try Again calls `flush()`; if that fails the sheet comes back. A quit closes
the sheet when it is requested (`QuitDependencies.quitRequested`) and no
notice opens while `QuitCoordinator.isActive`, so the quit's own prompts are
the only ones up; before review of PR #346 a failure that became sustained
while a quit was asking a page opened the sheet under it. A failure that
became sustained during a quit the person then cancelled is announced at the
next change, as is a failure with no window to attach to.

The refusal reaches `StorageHealth` from the stores, not from the 61 call
sites: `TabStore.commit` tells its journal about a commit it refused, and
`ApplicationStore.commit` does the same for a refused admission. A dry run
through `rejection(of:)` tells nobody. Whether a refusal deserves the
person's attention is decided by what the edit is, in one place
(`TabEdit.isBookkeeping`, `ApplicationEdit.isBookkeeping`, and for a batch
`[TabEdit].isBookkeeping`):

| Kind | Edits | A storage refusal |
| --- | --- | --- |
| The person's own edit | Insert, move, remove, restore, rename, icons, themes, Spaces, splits, mute, manual archive, reopen, clear the Archive, a reopened window | Announced |
| Bookkeeping the app repeats or derives | `expect`, `recognizeWindow`, `retireWindow`, `reportPage`, `linkSession`, `markViewed`, automatic archive, `putArchive`, any batch that writes a transfer record (every step of a move, the tab `publish` inserts included), and every application edit but a reopened window | Quiet; the next pass writes it again. `TabTransfers` announces a move refused before its decision itself, once. |

A rejection for any other reason, such as an unknown record or a cycle, is
still dropped where it was: the edit was not valid and nothing changed. A
close whose archive edit is refused has already ended its page, so the row
stays as an unloaded tab. A private context has no queue, so its edits are
accepted while the regular storage is blocked and nothing about it is shown.
`storageSuperseded` is not announced: the Restore that causes it relaunches
at once.

`WriteQueue.acknowledged` and `StorageCoordinator.changed` had no reader and
are gone; the queue's `changed` is what the coordinator reports from.

## Launch

1. With no `selection.json` and no stored generation, a data directory that
   holds `sidebar.json` is [imported](#importing-the-legacy-files). One
   without it that holds a dated copy of it that reads is refused as an
   import whose sidebar cannot be read, and the alert below offers the copy.
   Any other directory gets a first generation: a "Personal" Space in
   the default profile with one tab in one window, origin `firstLaunch`.
   `windows.json` or the session mapping alone does not change that. They
   hold window records and session links and no tab, so there is nothing to
   import, and they stay where they are. Once
   a selection exists the legacy files are never imported again. Either
   writer writes `import.json`
   naming its generation before it moves the generation into place and
   removes it after the selection is written. A launch that finds that marker
   and no selection removes the unselected generation and starts again. A
   launch that finds a generation, no selection and no marker refuses: the
   legacy files may be older than what the generation holds.
2. The selected generation is opened. A selection or application database that
   is newer, damaged or missing refuses the launch (`disabled`): nothing is
   written, no import replaces it and the app quits after an alert. The alert
   offers each backup that verifies. Choosing one restores it into a new
   generation, selects it and relaunches. The data that could not be opened
   stays on disk, and an unreadable `selection.json` is moved aside under a
   new name before the new one is written.
3. Each context database is opened only when its profile exists. A profile the
   engine does not list, a newer schema, a failed `quick_check`, a file of
   another kind or of another profile, or any error while its records are
   read (a row that does not decode, a missing table) puts that one context in
   quarantine: the file is not opened for writing, its Space references are
   kept in the directory's stored order, and `openContext` refuses to create a
   database in its place. The other contexts load.
4. Transfers are [recovered](#moving-a-tab-to-another-profile) before any
   window opens, and the session generation is advanced.
5. With no Space left to show, a "Personal" Space is made in the default
   profile. If that profile's own database is the one in quarantine the
   launch is refused as in step 2.
6. A backup named `launch` is taken when the stored revisions differ from the
   newest backup of the generation, so each launch that follows a change
   leaves a restore point. Ody before the migration kept a dated copy of
   `sidebar.json` on the same occasion.

An unreadable `sidebar.json` or `windows.json` refuses the first import
(`importRefused`) and changes nothing. That alert offers the current sidebar
without its window records, when it reads, and each dated legacy copy. The
choice is imported into the first generation. The legacy files stay as they
were.

A missing `sidebar.json` beside a dated copy that reads is refused the same
way, as `sourceUnreadable("sidebar.json")`, and the choice is imported with
the `windows.json` that is there. Before, that directory got a first
generation, and the copies were never offered again: they serve only a
refused first import. A dated copy that does not read counts for nothing, so
a directory with only such copies starts clean and keeps them. The next
launch of a refused directory decides again from what it finds.

A refused launch prints `storage did not open` with the reason to standard
error. The import's accounting and issues are in the generation's
`legacy_import` table.

## Importing the legacy files

`LegacyImporter` reads `sidebar.json`, `windows.json` and the session mapping,
records each file's size and SHA-256, plans the records with the
[conversion policy](../tab-model/README.md#converting-the-legacy-state), writes
them into a staged generation, reads that generation back and compares it with
the plan, and only then moves it into place and selects it. It never writes to
the data directory outside `Storage/`.

| Recorded | Where |
| --- | --- |
| Every source record's mapping: kind, source ID, scope, target kind and ID, profile and disposition (`retained`, `copied`, `carried`, `dropped`) | `legacy_mapping` |
| Values the records had no field for when the import was written: a Space's theme and import origin, a live folder's address, a split pane's name and icon, each window record | `legacy_attribute` |
| Records that could not be placed, with their JSON | `legacy_unplaced` |
| Source digests, importer version, per-kind accounting and the issues | `legacy_import` |

IDs are kept where the legacy record has one and derived from the source ID
and its scope where a copy is made, so a second import of the same files gives
the same rows. The accounting balances source counts against retained, copied,
carried, dropped and unplaced ones for profiles, Spaces, window Spaces,
Favorites, pinned and ordinary tabs, window tabs, splits, folders, Archive
entries, windows, selections and session links. An imbalance, a field that
differs after writing or a source file that changed during the import discards
the staged generation and reports `importRefused`. So does a `sidebar.json` or
`windows.json` that exists and cannot be read or decoded. An absent
`windows.json` is imported without, an absent `sidebar.json` with no dated
copy that reads counts as first launch, and the next launch tries again. A session
mapping that exists and cannot be read is imported around and reported as
`sessionsUnreadable`.

Choices made here, Ody's own:

- A window's saved selection is carried when its tab landed in that window's
  list or in a list every window shows, and dropped with an issue otherwise.
  Two windows that had one ordinary tab selected each keep a selection: the
  second gets the copy.
- A session link follows its tab. A copy made for a window takes that window's
  own link, and a link whose tab or window is gone is dropped and counted.
- A Space whose profile the engine does not list is written to that profile's
  own database, which then waits in quarantine. It is not moved to the default
  profile.
- With no saved window, ordinary tabs go to a fixed recoverable window that is
  recorded as a closed window, so Reopen Closed Window brings them back.
- The legacy undo stack is in memory only, so there is nothing to import from
  it and the accounting says zero.

## Matching restored pages

A content's `SessionLink` is the engine's tab session ID, the window that held
the page and the launch generation that wrote it. At launch every link of an
earlier generation is a claim.

| Moment | What happens |
| --- | --- |
| A window opens a browser for a context | `register` notes that a batch is expected for that window and context. Registration ends with `finishedRestoringWindows()`; batches may arrive later. |
| A `restoredPages` batch arrives | Each page is matched by session ID within the batch's context, preferring the claim of the batch's window. The verdict is `bound`, `unmatched`, `wrongContext` (the ID is claimed in another context), `duplicatePage` (twice in one batch), `duplicateContent` (its content is already bound), `retired` or `refused` (the content is gone or the window cannot take it). Claims of that window and context that no page matched are retired, so an empty batch resolves them. |
| The user selects a tab whose claim is pending | `fallback` retires the claim before the page is made from the saved address. A page that arrives for it later is `retired` and dropped. |
| A capture | Live pages get a link of the current generation. A pending claim keeps its old link, so an early write cannot lose it. |
| No batch arrives | The claims stay pending through the quit and are claims again at the next launch. |

One page binds one content and one content binds one page. A window's
`RestoredPages` hands each batch to the reconciler and installs the pages it
bound. A page with any other verdict, or one whose content the window cannot
take any more, is dropped.

## Moving a tab to another profile

`TabTransfers` recreates a tab in another regular context with a new tab ID
and new content IDs. It carries the addresses, titles, mute setting, custom
title, icon, dates and split layout, and nothing else: no session link, opener,
live link or page.

| Step | Writes | Interrupted here |
| --- | --- | --- |
| `prepare` | Nothing. Checks both contexts, the destination list and reserves the tab in memory. | Nothing to undo. |
| `approve` | Nothing. Closes the tab's pages through the runtime; a refusal cancels. The plan is then taken again from the source under the IDs chosen at `prepare`, so what changed while the pages closed moves with the tab. | Nothing to undo. |
| `stage` | A hidden `staged` record in the destination, flushed. | Recovery discards the stage: the source never decided. |
| `decide` | In one source transaction, the tab is removed if it is unchanged since `approve` and a `decided` record is kept with the original. Flushed. This is the commit point. | Recovery finishes the move. |
| `publish` | In one destination transaction, the record becomes `published` and the tab is inserted: at the requested place, else in a window's ordinary list, else pinned. | Recovery publishes once, by the move ID. |
| `acknowledge`, `retire`, `release` | The source record becomes `finished`, the destination record goes, then the source record. `release` drops the plan with the source record and leaves that last write to the queue's own retry: nothing waits on it, and a launch that still finds the `finished` record releases it again. | Each is repeatable. |

A cancel before `decide` clears the stage; after it the move is `committed` and
only finishes. A source tab whose place, contents or any carried field changed
after `approve` is rejected with `changedSince`, so the destination never
receives an older tab than the one the source gives up. While a record is
unresolved its Space cannot be removed
(`transferPending`), its profiles cannot be deleted, and no backup is taken.
A context that is unavailable at recovery leaves the records in place
(`deferred`). Moving a whole Space to another profile is not built; see the
[store shell](../store-shell/README.md).

### Finishing an interrupted move in the session

Before Phase 10 a move that failed after `decide` stayed as it was until the
next launch or backup: the tab was gone from its source, the plan kept its
reservation, and `ItemMoves` dropped the error. Now `transfer` throws
`interrupted` for a move whose source decided, and `finishLater()` runs
`recover()` again after 1 s, doubling to 30 s, until no context holds a
transfer record (`stranded`). `recover()` is the launch's own recovery, so
each step is the repeatable one from the table, the move ID still decides
whether the destination already has the tab, and the plan is released only by
`release`. The launch starts the same loop when its recovery left a record
deferred.

`stranded` counts stored records, so the plan has to go in the same step as
the last record. Until review of PR #346 `release` dropped the plan only after
its final flush: a flush that failed there left no record to retry and a plan
that blocked profile deletion and backups for the rest of the session (run:
0 records, 1 plan, `unresolved` 1). `release` now drops both together.

`ItemMoves` counts an interrupted move as made, shows "Still moving the tab…"
in the window it started from, and waits on `settled(_:)`. The toast counts
every move still pending from that window, so a second interrupted move makes
it "Still moving 2 tabs…" and the first one finishing brings it back to one
instead of taking it away. It goes when the last one finishes; the selection
and a Little window's close follow as they do for a move that finished at
once. Another toast in that window replaces it until the count next changes. A failure before the decision cancels as before; a
stage that could not be cleared is discarded by the same loop.

## Backups and Restore Data

`BrowserStorage.backup` recovers transfers, captures and flushes as a
[quit](#quitting) does and refuses if anything is unsaved. `BackupStore` then
copies each database with `VACUUM INTO` into a staging folder, writes the
manifest, verifies the set and only then renames it into place and rotates
older ones. Rotation counts a [pinned](#superseded-generations) backup in its
tier and never removes it. A quarantined context is copied byte for byte with
its journal.
Retention is
Arc's documented tiers, as for the dated copies Ody made before: the newest 10 of today, one
a day for the 10 days before, one a week for the month before that, one a
month for the year before that.

Verification checks every file's size and digest, opens each database
read-only with the launch checks, compares its revision with the manifest and
resolves every Space reference to a shared Space in the same set.

Restore verifies the backup, copies it into a staged generation, clears the
session links of the restored contexts (they name pages of a session that no
longer matches), opens the staged generation as a launch would, takes a
`preRestore` backup of the current generation, moves the stage into place and
selects it. Any failure discards the stage and leaves the selection alone. The
running app is then superseded and has to relaunch.

Help ▸ Restore Data reads a `RestoreDataSource`: the points with their date,
tab and Space counts and outline, the current summary, and the restore. The
source is the storage's backups. A backup that fails verification is listed
as unreadable and cannot be chosen. The outline also lists each Space's
Favorites, which are kept by Space. The dated `sidebar.json` copies that
Ody made before the migration are not listed. They stay on disk and serve only a refused
first import.

A browser import takes a backup named `import` before it writes, as Ody
kept the earlier sidebar before the migration.

Backups hold no favicons or other assets yet; the manifest has an empty
`assets` list for them.

## Closed windows

The coordinator reports a closed regular window through `windowClosed`.
`ClosedWindows` saves the window's shown Space and its selection by Space,
checked against current membership, and marks it closed with the time. Its
ordinary lists stay in the context databases under the window's ID. Standalone,
incognito and Little windows leave no record; a window that owns its Space is
retired and forgotten when it closes.

Reopening consumes the record once, the newest first or one by ID, drops a
selection whose tab is gone and returns the window under its original ID. The
pages are made on demand from the saved addresses, not from the engine's
closed session. The eleventh closed window evicts
the oldest: its ordinary tabs are archived as automatic entries and the window
is retired in each profile, and only then is the record dropped. A profile that
refuses the archive leaves the record in place, one over the limit, and the
next close tries again. The eviction is Ody's own, as Arc's limit was not
traced.

## Quitting

The [quit](../window-runtime/README.md#quitting) flushes the storage: a capture of live session links, window selections and the
last Space, then every queue. A capture that a blocked profile refuses is taken
again once the queues have drained, and the flush succeeds only with it
recorded. Either failing shows the same prompt. Try Again
flushes again; Keep Browsing ends the attempt with nothing frozen, the pages
alive and the failed batches still queued for the next retry. The storage is
frozen only when the quit commits, after the final write succeeded.

## Limits

- The storage notice and the pending-move toast are Ody's own; what Arc shows
  for either is not known.
- Failing writes were made by a wrapper around the database writers in a
  scratch build, on the stub and on the live engine: one failed write, a
  failure that lasts, a full queue, recovery, a quit while failing, and for a
  move a failure before the decision, at the source's own save, at
  publication once and for 8 s, at the last save of `release`, a destination
  queue already full at `prepare` and one that fills while the move is
  pending, two moves pending at once, and a process ended with the move
  pending. A failure that becomes sustained while a quit is asking a page was
  run on the stub only: the live engine asks only after a real click. A
  full disk or a database that cannot be opened was not produced. No sheet or
  toast was looked at on screen: the runs read the sheet's text and the
  toast's message from the app.
- A write that never recovers keeps the notice dismissed after Keep Browsing
  until an edit is refused or the person quits. There is no reminder on a
  timer.
- A move interrupted towards a profile whose context is closed is retried
  every 30 s for the rest of the session and finishes at the next launch.
- A quarantined context keeps the session links it was stored with.
- A reopened closed window gets fresh pages, not the engine's closed session.
- A superseded generation is removed only when a pinned backup is proven to
  hold the same content. Every other one stays, so `Storage/` still grows
  without a bound. [Superseded generations](#superseded-generations) has the
  rule and what stays.
- The Restore Data window and the alert of a refused launch were built and
  their source exercised by the rehearsals of briefs 39 and 40. Neither was
  driven by real input.

## Superseded generations

A generation stops being the selected one only when a Restore selects
another: Help ▸ Restore Data, or a restore from the alert of a refused launch.
A legacy import and a first launch write the first generation, and one that
was interrupted is removed at the next launch. Nothing reads a superseded
generation afterwards. Launch opens the selected one, a backup copies the
selected one, and `storedGenerations()` only tells an empty `Storage/` from a
damaged one. A superseded generation stays on disk whole, with its
application database and every context database, unless it is removed as a
duplicate.

### What is removed

After a launch has opened the selected generation, `BrowserStorage` hands the
others to `SupersededGenerations` on a detached task at utility priority. The
launch itself only lists `generations/`, and starts nothing when the selected
generation is the only folder there. Nothing starts either when the launch
quarantined a context, a transfer is unresolved or writing is frozen.

A generation is removed only when all of this holds:

- It is not the selected generation and not the selected one's parent.
- No import is pending, `staging/` is empty and `Storage/` holds no
  `selection.unreadable-*` file from a refused launch. Any of the three stops
  the whole pass, and so does a selection or a selected manifest that does not
  read.
- Its folder holds exactly `manifest.json`, `application.sqlite` and
  `contexts/` with one `<profile>.sqlite` per context. A journal, a hidden
  file or any other entry keeps it.
- Its manifest reads and names it, and it opens read-only as a launch opens
  it, with no context quarantined.
- A backup names it as its generation, has no quarantined copy, holds the
  same files, verifies, and each of its databases has the same content digest
  as the generation's.

The content digest is SHA-256 over a database's `application_id`, its
`user_version`, every `sqlite_master` entry and every row of every table, each
value with its storage type, the rows ordered by all their columns. It is
taken a megabyte at a time, each piece hashed together with the digest so
far, through the hash `BackupManifest.swift` already has, so the persistence
target imports nothing new. File bytes
differ between a database and its `VACUUM INTO` copy, and two databases with
the same revision and row counts can hold different content, so neither
decides.

### Steps

1. `pin.json` is written into the proving backup: the generation's id and the
   digest of each database. It is written under another name, synced with
   `F_FULLFSYNC`, renamed into place, and the folder is synced.
2. The pin is read back, the backup verified again and its databases compared
   with the pin.
3. The generation's folder is renamed to `generations/.superseded-<id>`, which
   `storedGenerations()` skips.
4. At a later launch, a pinned backup of that id that still verifies and
   still matches its pin lets the folder be deleted. When there is none, the
   folder is renamed back.

A launch never deletes a folder it set aside itself, so the pin has survived a
relaunch before anything is deleted. Each step can stop anywhere. A pin with
its generation still in place is proven again. A folder set aside waits for
its pin's check. A deletion that stopped half way finishes, because the proof
is in the pin and not in the folder.

`BackupStore.rotate` is the only code that removes a backup. It skips one
with a `pin.json`, readable or not, so a pinned backup has no expiry and the
tiers of the others are counted as before. Restore Data lists a pinned backup
like any other.

### What stays

- The selected generation and its parent, always.
- A generation whose backup rotated out before this was built, or whose
  backup differs in content. A Restore from the running app takes the
  `preRestore` backup in the same main-actor turn that supersedes the storage,
  so the two are equal unless something changed the files afterwards.
- A generation that a restore from a refused launch replaced. It could not be
  opened and no backup of it was taken. While it is the parent the rule keeps
  it, and afterwards it has no equal backup or does not open.
- Anything unreadable or quarantined, a folder with entries the layout does
  not name, and a folder whose name is no generation id.

This is not a bound on growth. A removal trades the generation for its
backup, which then stays for good: one copy of the databases per Restore
remains where there were two until the backup rotated out. A generation that
cannot be proven a duplicate stays whole, and each launch examines it again,
off the main thread.

### How it was checked

On 2026-12-28, on disposable fixtures only. No profile of a person was
opened, and nothing outside a scratch folder was written or removed.

A harness target, added for the run and removed before the commit, built
each fixture through the storage's own types: a first generation, edits, a
backup, a Restore through `RestoreOperation`, and so on. It then called
`SupersededGenerations.settle()` and `BackupStore.rotate` and read the folders.
All 29 checks passed:

| Case | Result |
| --- | --- |
| One Restore | The parent and the selected generation are both kept |
| Two Restores | The first generation is set aside, proven by the `preRestore` backup of the first Restore, and the pin is on disk before the folder moves |
| The same pass again | Nothing is deleted in the pass that set the folder aside |
| Rotation three years later, between the two passes | Every unpinned backup is removed and the pinned one stays |
| The next pass | The folder is deleted |
| A Restore from the pinned backup afterwards | Gives back the content of the generation that was removed |
| A pin whose generation is still in place | Proven again and the pin rewritten |
| A deletion stopped half way | Finished at the next pass |
| A pin whose digests no longer match the backup | The folder is renamed back |
| The backup removed or damaged while the folder is aside | The folder is renamed back and kept, as `noEqualBackup` |
| A backup with the same revision and row counts and different content | Kept |
| A folder with an extra file | Kept |
| A context database that does not open, an application database that does not open | Kept, as `quarantined` and `unreadable` |
| A pending import, a staged generation, a `selection.unreadable-*` file | Nothing is examined |
| No backup at all, a folder that is no generation id | Kept, left alone |
| A capture's own rotation | Keeps the pinned backup |

In the app, a renamed scratch copy on the live engine was launched three
times on a fixture with two Restores behind it, and stopped from outside
each time:

| Launch | `generations/` | The proving backup |
| --- | --- | --- |
| Before | Three folders | No pin |
| First | The first generation as `.superseded-<id>`, the parent and the selected one | `pin.json` |
| Second | The parent and the selected one | `pin.json` |
| Third | The same | The same |

Each launch opened its window on the selected generation and added its own
launch backup, as before.

Not run: a power loss between the steps. The interrupted states were built by
hand, one for each step, and `F_FULLFSYNC` is taken on its documentation.
Read errors of the disk under a database were not staged either: a database
that does not open stands for them.

## Retired scaffolding

Briefs 14–18 ran the storage beside the old model, behind `ODY_MODEL=candidate`,
with a fault probe (`ODY_STORAGE_FAULT`), a profile override, a held restore in
the stub and a scripted rehearsal that wrote a report. Brief 40 made the
storage the launch path and brief 41 removed all of those, with the hooks on
`SidebarStore` and `WindowModel`. The variables are no longer read. The
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-4--storage-and-migration)
records each removal and what was kept: the import, as a versioned reader with
a permanent owner.
