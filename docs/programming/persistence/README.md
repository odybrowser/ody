---
title: Persistence and recovery
description: Follow a commit to disk, add a saved field without breaking old data, and understand what recovers after a crash or a damaged file.
---

# Persistence and recovery

Rename a pin and both windows on its Space show the change. Relaunch and you
should see the name again, after a normal quit and after most crashes too.
What survives depends on *whether the write happened*, and a commit is
written within half a second.

**You will learn**

- which file holds what
- when a write happens, and what is lost without one
- how to add a saved field that old data can live without
- what the app does with data it can't read
- how backups, restore and quitting protect the data

## Know what is saved where

The files live in the data directory. A release uses
`~/Library/Application Support/Ody`. Development and stub builds use
`org.odybrowser.Ody.dev` and `org.odybrowser.Ody.stub` beside it, and
`ODY_DATA_DIRECTORY` overrides either.

| Data | Where | Written |
| --- | --- | --- |
| A profile's Spaces, folders, tabs and Archive | `Storage/generations/<id>/contexts/<profile>.sqlite` | After each commit |
| The order of Spaces, each window's shown Space, selection and local state, closed windows | `Storage/generations/<id>/application.sqlite` | After each commit, and at a capture 2.8 s after a change |
| Which generation is in use | `Storage/selection.json` | When a generation is first written or restored |
| Restore points | `Storage/backups/` | At launch after a change, before a browser import and before a restore |
| Favicons | `favicons/<contentID>.png` | At once; unused ones go at a capture |
| Sidebar width and mode, window frames, simple switches | `UserDefaults` | At once, by the feature |
| Ad-blocker settings | `AdBlockSettings.json` | At once |
| Cookies, history, passwords, page history | Chromium's profile folders | By the engine |

An incognito context has no database. Nothing an incognito window holds is
written under `Storage/`. The [storage notes](../../features/storage/README.md)
describe every file and table.

**Live pages aren't saved.** A content stores a URL and a title. After a relaunch
it gets a new page, or one the engine restored from its own session, matched
by the session link the content was saved with.

`sidebar.json` and `windows.json` are the files of earlier versions. Ody reads
them once, to make the first generation, and never writes them. See
[the import](#the-first-generation).

## Follow a write

A [commit](../state/README.mdx) hands its change to
[`StorageCoordinator`][coordinator], which puts it on the
[`WriteQueue`][queue] of that context's database:

```swift
package func committed(_ change: TabStoreChange) {
    guard !change.context.isPrivate else { return }
    queues[change.context]?.enqueue(ContextBatch(change))
}
```

A batch is one revision's changes and is written in one transaction, with the
revision. The queue decides when:

| Change | Written |
| --- | --- |
| Anything that adds, removes or moves a record | At once, on the next turn of the main actor |
| A change that only replaces a tab's own values, such as a title | After 500 ms without another, and 2 s at the latest |

Changes of the second kind merge while they wait, so a page that sends ten
titles in a second costs one write. Unlike a timer that restarts on every
change, the wait has an upper limit.

A write that fails stays at the head of its queue and is tried again after
1 s, doubling to 30 s, so the order on disk is the order of the commits.
[`StorageHealth`][health] is the one place that knows the queues are in
trouble. It shows a notice once the same write has failed three times and
when a full queue refuses an edit; see
[when writing keeps failing](../../features/storage/README.md#when-writing-keeps-failing).
A commit you make with `try?` needs no reporting of its own for that case:
the store tells the coordinator about every commit it refuses.

A transaction is atomic: a crash halfway leaves the database before it or
after it. That promise covers **one database**. A change that spans two, such
as [moving a tab to another profile](#span-more-than-one-database), needs a
record of its intent.

### What a crash loses

Assume a regular window, a responsive app and successful writes.

| What changed | Survives? |
| --- | --- |
| A new tab, a move, a close, then a crash | Yes |
| A rename, then a crash 1 s later | Yes |
| A page's new title, then a crash 100 ms later | No. The content keeps the title it had |
| A window's new selection, then a crash 1 s later | No, unless a capture that an earlier change scheduled ran in between |
| Any of these, after a normal quit | Yes |

A window's selection, its recency and the session links of live pages are
gathered by a capture, 2.8 s after a change and at quit.

### When a write fails

A full disk or a locked file rolls the transaction back. The batch stays at
the head of its queue and is tried again after 1 s, then at doubling
intervals up to 30 s. Nothing is dropped: at 256 waiting batches the store
refuses further commits with `storageBacklog`. A quit that cannot write asks
whether to try again or keep browsing.

## Add a saved field

The records in memory are separate from the rows on disk.
[`ContextWriter`][writer] and [`ContextReader`][reader] convert between them,
so a new property compiles, works, and is **gone after relaunch** until it has
a column. A Space's theme shows the three places.

```swift
// 1. The column, as a new migration in ContextSchema
migrator.registerMigration("v2") { db in
    try db.execute(sql: """
        ALTER TABLE space ADD COLUMN theme TEXT;
        PRAGMA user_version = 2;
        """)
}

// 2. Writing, in ContextWriter
INSERT INTO space (id, name, icon, scope, scope_window, theme) VALUES (?, ?, ?, ?, ?, ?)

// 3. Reading, in ContextReader
theme: try StoredTheme.theme(in: row)
```

Raise `ContextSchema.version` with the migration. A value that belongs to no
context goes through `ApplicationSchema` and its reader and writer the same
way.

### Keep old data readable

- **Add, don't change.** A migration adds a nullable column or a table. Read
  `NULL` as "written before this field".
- **Never edit a shipped migration.** GRDB records each by name, so a database
  that already ran `v2` will not run it again.
- **An older app refuses a newer database.** It sets a newer context aside
  untouched and refuses to start on a newer application database, so a field
  it doesn't know is never dropped by a write.
- **Backups carry the schema they were made with.** A restore opens them as a
  launch would, migrations included.

### Check your field

Create a disposable directory and reuse it for each launch in this shell.

```sh
profiles=$(mktemp -d)
ODY_DATA_DIRECTORY="$profiles" scripts/run.sh --stub
```

1. Start the stub with the commands above. For later launches, repeat only the second line.
2. Change the value, wait a second and read the column with `sqlite3`.
3. Quit and relaunch. Is it back?
4. Copy a data directory made before your change and launch on the copy. Does
   the migration run, with every tab still there?

Step 4 is the one that protects people's existing data.

## What happens to unreadable data

A launch opens `selection.json`, the application database and then one
database per profile. Each is checked: its kind, its schema version, SQLite's
`quick_check`, and that its rows decode into records that pass
[`validate`][validate].

| What can't be read | What happens |
| --- | --- |
| One profile's database | That context is **set aside**. The file is not opened for writing, its Spaces keep their place in the order, and the other profiles load. An alert says so once. |
| The selection or the application database | The launch is **refused**. Nothing is written. An alert offers each backup that verifies, restores the chosen one into a new generation and relaunches. |
| The default profile's database, with no other Space to show | Refused in the same way. |
| The profile of a database is missing from the engine | Set aside, and shown again when the profile returns. |

In every case the data that could not be read stays on disk exactly as it is.
The log has `Ody: storage did not open` with the reason.

`validate` also runs on every commit, so an edit that breaks the records
fails at once and is never written. A database that fails at launch was
damaged outside the app or written by a newer one.

## The first generation

A data directory without `Storage/` is either new or an earlier version's.

- With no `sidebar.json`, [`FirstGeneration`][first] writes one Space named
  "Personal" with one window.
- With one, [`LegacyImporter`][importer] reads `sidebar.json`, `windows.json`
  and the session mapping, writes their records into a staged generation,
  reads that generation back, compares it with the plan and only then moves it
  into place and selects it. The old files are left untouched.

A file that exists and cannot be read refuses the import and changes nothing.
Once a selection exists the old files are never imported again.

## Recover from a backup

A backup is a folder with a copy of every database and a manifest of their
sizes, digests and revisions. Ody takes one at launch when the stored
revisions differ from the newest backup, so each launch that follows a change
leaves a restore point. It keeps up to 10 from today and thins out older ones.

**Help ▸ Restore Data…** lists them. Choosing one:

1. verifies the backup and copies it into a staged generation
2. opens the staged generation as a launch would
3. takes a `preRestore` backup of the current generation
4. moves the stage into place and writes `selection.json`

Any failure discards the stage and leaves the selection alone. Earlier
generations are never rewritten.

After a restore the running app holds the records of the generation that was
replaced. [`StorageCoordinator`][coordinator] is marked superseded and every
further commit is refused with `storageSuperseded` until the relaunch, so
nothing from the old session reaches the restored data.

## Quit in the right order

Quitting closes pages. If those closes were saved as user actions, you would
come back to an empty sidebar. [`QuitCoordinator`][quit] prevents that with
its order:

1. **Downloads agree.** A refusal ends the attempt.
2. **Everything is flushed** while the pages are alive.
3. **Every page agrees to leave**, through its `beforeunload` handler. A
   refusal ends the attempt and nothing was frozen.
4. **The final state is captured and flushed**: Peeks go to the Archive,
   session links and selections are recorded.
5. **The quit commits.** The storage is frozen, so the page closes that
   follow change nothing, and the engine saves its sessions and terminates.

A flush that fails at step 2 or 4 asks Try Again or Keep Browsing. If your
feature has state to flush at quit, add it to the capture. A process killed
with `SIGTERM` skips all of this and behaves like a crash.

## Span more than one database

Some work touches two databases, or the engine and a database, and no single
transaction covers both. Moving a tab to another profile removes it from one
context and adds it to another. A crash in between must not lose the tab or
leave two.

[`TabTransfers`][transfers] writes down its intent first:

1. A hidden `staged` record goes into the destination.
2. In one source transaction the tab is removed and a `decided` record is
   kept with the original. **This is the commit point.**
3. In one destination transaction the tab is inserted and the record becomes
   `published`.
4. The records are cleared.

Recovery reads the records. A stage without a decision is discarded. A
decision is finished, once, by its move ID. It runs at launch, and again in
the session, 1 s after a move fails past its commit point and then at
doubling intervals, until no record is left.

A browser import uses the same shape with the engine:
[`ImportProfiles.reserve`][reserve] saves the new profile IDs to
`PendingImport.json` before the engine creates them, and the next launch
removes the profiles that no committed Space uses.

Use this shape for your own multi-step work: record the intent, do the work,
commit with one transaction, then clear the record. Recovery must be safe to
run twice.

## Where to make a change

| To change | Go to |
| --- | --- |
| The columns of a tab, folder or Space | [`ContextSchema`][schema], [`ContextWriter`][writer] and [`ContextReader`][reader] |
| What a window remembers | `ApplicationSchema` and [`SavedWindow`][saved-window] |
| The rules records must satisfy | [`ContextRecords.validate`][validate] |
| When writes happen | [`WritePolicy`][policy] and [`WriteQueue`][queue] |
| Backups, verification and restore | [`BackupStore`][backups] |
| A feature's own settings | A small store with its own file, as [`AdBlocker`][ad-blocker] |

## Check your understanding

You add `var note: String?` to `Space` and a case `.setSpaceNote` to `TabEdit`,
and run the app on your existing data. You set a note and relaunch.
**What do you see, and is anything lost?**

<details>
<summary>Show the answer</summary>

**The note is gone and everything else is there.** The commit changed the
records in memory, and the writer saved the Space's row without the note
because no column holds it. Nothing was damaged: the existing columns were
written as before.

Add the column in a new migration, write it and read it, and the note
survives. Data from before the migration reads `NULL`, which the optional
property takes as no note.

</details>

## What next?

- [Shared state and mutations](../state/README.mdx): how a commit gets here.
- [Events and concurrency](../events/README.md): cancelling and replacing tasks
  such as a queue's timer.
- [Durable storage](../../features/storage/README.md): the full layout, the
  import's accounting and the choices made.

[coordinator]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/StorageCoordinator.swift
[queue]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/WriteQueue.swift
[policy]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/WritePolicy.swift
[health]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/StorageHealth.swift
[schema]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyPersistence/Schema/ContextSchema.swift
[writer]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyPersistence/Context/ContextWriter.swift
[reader]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyPersistence/Context/ContextReader.swift
[validate]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Records/Invariants.swift
[first]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/macOS/FirstGeneration.swift
[importer]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/LegacyImport/macOS/LegacyImporter.swift
[backups]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyPersistence/Backups/BackupStore.swift
[saved-window]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/SavedWindow.swift
[quit]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/QuitCoordinator.swift
[transfers]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Transfers/TabTransfers.swift
[reserve]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Import/macOS/ImportProfiles.swift
[ad-blocker]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/AdBlocker/AdBlocker.swift
