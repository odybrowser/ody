---
title: Persistence and recovery
description: Follow an edit to disk, add a saved field without breaking old files, and understand what recovers after a crash or a bad file.
---

# Persistence and recovery

Rename a tab and both windows show the change immediately. Relaunch after a
normal quit and you should see the name again. A crash a second after the edit
can lose it. What survives depends on *when* the last write happened.

**You will learn**

- which file holds what
- when a save happens, and what is lost without one
- how to add a saved field that old files can live without
- what the app does with a file it can't read
- how backups, restore and quitting protect the data

## Know what is saved where

The files live in the data directory. A release uses
`~/Library/Application Support/Ody`. Development and stub builds use
`org.odybrowser.Ody.dev` and `org.odybrowser.Ody.stub` beside it, and
`ODY_DATA_DIRECTORY` overrides either.

| Data | Where | Written |
| --- | --- | --- |
| Profiles, Spaces, tabs, folders, the Archive | `sidebar.json` | 2.8 s after the last edit |
| Each window's Space, selection and sidebar width | `windows.json` | In the same save |
| Which engine tab belonged to which sidebar tab | `StorableSessionRestorationData.json` | In the same save |
| Favicons | `favicons/<tabID>.png` | At once; unused ones go at a save |
| Ad-blocker settings | `AdBlockSettings.json` | At once |
| Simple switches | `UserDefaults` | At once, by the feature |
| Cookies, history, passwords, page history | Chromium's profile folders | By the engine |

Ody excludes incognito windows from `windows.json` and their private sidebars from `sidebar.json`.
Window frames belong to AppKit. The [saved state notes](../../features/saved-state/README.md)
describe every key.

**Live pages aren't saved.** A tab stores a URL and a title. After a relaunch it
gets a new page, or one the engine restored from its own session.

## Follow a save

An [edit](../state/README.mdx) ends with `scheduleSave`:

```swift
private func scheduleSave() {
    guard !frozen else { return }
    pendingSave?.cancel()
    pendingSave = Task { [weak self] in
        try? await Task.sleep(for: .seconds(2.8))
        guard !Task.isCancelled else { return }
        self?.save()
    }
}
```

Each edit cancels the last timer and starts a new one, so a burst of edits
becomes one write. It also means **steady editing keeps pushing the write
back**. There is no upper limit.

[`save`][store-save] then builds a snapshot of the state as it is *now*, and
[`SidebarPersistence.write`][write] puts it on disk:

1. Stop if this file is [disabled](#what-happens-to-an-unreadable-file).
2. Encode it, and stop if the bytes match the last write.
3. Before the first `sidebar.json` write of a launch, keep a dated copy.
4. Write atomically: a new file replaces the old one in one step.

A crash halfway leaves the old file or the new one, never half of each. That
promise covers **one file**. `sidebar.json` and `windows.json` are written one
after the other, so a crash between them can leave a window pointing at a Space
that doesn't exist. Loading has to cope, and falls back to the first Space.

### What a crash loses

Assume a regular window, a responsive app, successful writes and no other saves.

| What changed | Survives? |
| --- | --- |
| A rename, then no edits for 5 s, then a crash | Yes |
| A rename, then a crash 1 s later | No |
| A page's new title or URL, then a crash | Only if something else caused a save in between |
| Any of these, after a normal quit | Yes |

Titles and URLs change constantly, so `setSavedPage` updates memory without
scheduling anything. The values ride on the next save.

### When a write fails

A full disk or missing permission is logged, and the app carries on. Nothing is
shown and no retry is scheduled. The next save tries again, because the
last-written bytes are only recorded after a success. Look for
`Ody: couldn't save` in the log.

## Add a saved field

The saved shape is separate from the in-memory one.
[`SidebarSnapshot`][snapshot] converts between them. That lets the model change
without changing the file, but it also means a new field may need work here.

`SidebarTab` isn't `Codable`. A new property compiles, works, and is **gone
after relaunch** until you add it in three places. Take the mute status, in
[`SidebarSnapshot.Item`][item]:

```swift
// 1. The key
case container, splitView, customInfo, savedMuteStatus, liveURL, gitHub

// 2. Reading, inside init(from:)
muteStatus: try values.decodeIfPresent(SidebarTab.MuteStatus.self, forKey: .savedMuteStatus),

// 3. Writing, inside encode(to:)
try values.encodeIfPresent(tab.muteStatus, forKey: .savedMuteStatus)
```

`SidebarSpace` is `Codable`, so an **optional** property there is saved without
extra code. `SidebarProfile` is too, but it lists its `CodingKeys`, so add the key
as well. A non-optional property isn't safe in either: Swift's
generated decoder requires the key even if the property has a default value, and
every existing file would fail to load.

### Keep old files readable

- **Read with `decodeIfPresent`** and pick a default that means "older file".
- **Don't reuse a key for a new meaning.** The tab's `title` shows the cost.
  It once held the page's title and now holds the user's name, so
  [the decoder][title] checks for `savedTitle` to tell the two apart.
- **Raise `version` only when an older app would misread the file.** An added
  key with a default doesn't need it. A new value for `type` fails in an older
  app either way.
- **Expect older apps to drop your key.** They ignore what they don't know, then
  save without it.

A rename produces this in `sidebar.json`. The example is shortened:

```json
{
  "id": "…",
  "savedTitle": "Inbox (3)",
  "title": "Mail",
  "type": "tab",
  "url": "https://mail.example.com/"
}
```

Clear the name and `title` is left out.

### Check your field

Create a disposable directory and reuse it for each launch in this shell.

```sh
profiles=$(mktemp -d)
ODY_DATA_DIRECTORY="$profiles" scripts/run.sh --stub
```

1. Start the stub with the commands above. For later launches, repeat only the second line.
2. Change the value, wait three seconds and read `sidebar.json`.
3. Quit and relaunch. Is it back?
4. Quit, delete the key by hand and relaunch. Does the default appear, with every
   tab still there?

Step 4 is the one that protects people's existing files.

## What happens to an unreadable file

Loading decodes the version, then the snapshot, then runs
[`validate`][validate]. Validation checks the tree: each parent and child agree,
each item is reached once, and each Space points at real containers.

If any step fails, or the version is newer than this app knows:

1. The file stays **exactly as it is**.
2. Its URL goes into `disabled`, so nothing overwrites it this launch.
3. The app starts with a default sidebar.
4. The log says `keeping sidebar.json as it is, not saving it this launch`.

Edits in that session work but aren't saved. Imports are refused too, through
`canImport`.

:::warning[Only the unreadable file is protected]

The other files still follow the default sidebar. The next save replaces
`windows.json` and the session mapping, and removes favicons for tabs that
aren't in the default sidebar. Copy the whole data directory before you debug a
bad file.

:::

`validate` runs when a sidebar is loaded, restored or imported. It doesn't run on
an ordinary save. A mutation that breaks the tree is therefore written without
complaint and **refused at the next launch**. If you see that log after your
change, suspect the mutation before the decoder.

## Recover from a backup

Before the first overwrite of each launch, Ody copies `sidebar.json` to
`sidebar.<date>.json`, named by the time the file was saved. It keeps up to 10
from today and thins out older ones. There are no copies of `windows.json`.

A failed copy is logged and doesn't stop the save.

**Help ▸ Restore Data…** lists the copies. Choosing one calls
[`SidebarStore.restore`][restore]:

```swift
func restore(_ backup: SidebarBackup) throws {
    try importProfiles.prepareForRestore(replacing: persistence.canSaveSidebar ? state : nil)
    try persistence.restore(backup)
    pendingSave?.cancel()
    frozen = true
}
```

[`persistence.restore`][persistence-restore] checks that the backup loads before
it touches anything. It then copies the current **file** and replaces it.
Edits still waiting for their save aren't in that copy.

The last two lines matter most. Memory still holds the *old* sidebar, so one more
save would undo the restore. `frozen` blocks every later sidebar save until the
app relaunches.

If `restore` throws, the store isn't frozen and the app shows the error.

## Quit in the right order

Quitting closes pages. If those closes were saved as user actions, you would
come back to an empty sidebar. [`applicationShouldTerminate`][quit] prevents
that with its order:

```swift
store.quitting = true
engine.saveSessionsForQuit()
store.saveSessionRestorationAndFreeze()
for window in windows { window.model.archivePeeks() }
store.saveAndFreeze()
engine.terminate()
```

1. **Every page has agreed to leave.** This runs only after downloads and
   `beforeunload` handlers have allowed the quit. A refusal cancels the quit.
2. **`quitting` is set**, so later `.closed` events leave the sidebar alone.
3. **The session mapping is saved** while windows still hold their pages.
4. **Peeks are archived**, then the last sidebar save runs without the delay.
5. **Both stores are frozen.** Later sidebar changes aren't saved.

If your feature has state to flush at quit, do it before `saveAndFreeze`. A
process killed with `SIGTERM` skips all of this and behaves like a crash.

## Span more than one file

Some work touches the engine and the sidebar, and no single write covers both.
An import can create profiles and then add Spaces that use them. A crash in
between would leave profiles nobody can see.

Ody writes down its intent first:

1. [`ImportProfiles.reserve`][reserve] saves the new profile IDs to
   `PendingImport.json` for the live engine or `StubPendingImport.json` for the stub.
2. The engine creates the profiles.
3. [`commitImport`][commit-import] validates the new sidebar, keeps a backup and
   writes `sidebar.json`. Memory changes only after that succeeds.
4. The record is deleted.

At the next launch, recovery compares the pending IDs with the saved sidebar.
It keeps listed profiles and tries to remove uncommitted profiles from the engine.
If the sidebar is unreadable, recovery defers cleanup. **The atomic sidebar
write decides which profiles belong to the user.**

Use the same shape for your own multi-step work: record the intent, do the work,
commit with one atomic write, then clear the record. Recovery must be safe to
run twice.

## Where to make a change

| To change | Go to |
| --- | --- |
| The shape of a tab, folder or split on disk | [`SidebarSnapshot.Item`][item] |
| What a window remembers | [`WindowRecord`][window-record] and `WindowModel.record` |
| Load rules for the tree | [`SidebarState.validate`][validate] |
| Writing, backups and pruning | [`SidebarPersistence`][persistence] |
| When saves happen | `SidebarStore.scheduleSave`, `save` and `saveAndFreeze` |
| A feature's own settings | A small store with its own file, as [`AdBlocker`][ad-blocker] |

A window property that should be saved also has to report its change, with
`store.windowStateChanged()`. Otherwise it waits for some other save.

## Check your understanding

You add `var note = ""` to `SidebarSpace` and run the app on your existing data.
**What do you see, and is anything lost?**

<details>
<summary>Show the answer</summary>

**You see the default sidebar.** `SidebarSpace` uses Swift's generated decoder,
which requires `note` even though it has a default. Your file has no such key,
so loading fails.

**Your tabs are safe in `sidebar.json`**, which isn't written this launch. The
saved windows and favicons may be replaced if you keep running. Quit, make the
property optional and relaunch.

</details>

## What next?

- [Shared state and mutations](../state/README.mdx): how an edit gets here.
- [Events and concurrency](../events/README.md): cancelling and replacing tasks
  such as `pendingSave`.
- [Saved state and recovery](../../features/saved-state/README.md): the full file
  format and Arc comparisons.

[store-save]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarStore.swift#L380-L425
[write]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarPersistence.swift#L110-L123
[persistence]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarPersistence.swift
[persistence-restore]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarPersistence.swift#L75-L84
[snapshot]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarSnapshot.swift#L12-L20
[item]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarSnapshot.swift#L68-L161
[title]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarSnapshot.swift#L98-L109
[validate]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarSnapshot.swift#L212-L248
[window-record]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarSnapshot.swift#L250-L328
[restore]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarStore.swift#L371-L378
[quit]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/ApplicationDelegate.swift#L212-L230
[reserve]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/ImportFeature/ImportProfiles.swift#L37-L62
[commit-import]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarStore.swift#L352-L367
[ad-blocker]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/BlockListClient/AdBlocker.swift#L113-L128
