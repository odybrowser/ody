# Tab model candidate

Ody implementation notes. The [tab domain](../../decisions/domain/README.md)
describes the intended model and the [product model
briefs](../../decisions/migration/model/README.md) the work. This page records
what briefs 05–08 built, the choices made while building it, and how to run it.

The candidate is not what Ody runs on. `SidebarState` and `SidebarStore` are
still the only writers of `sidebar.json` and `windows.json`, and a standard
launch never builds the candidate. It exists in a disposable configuration,
imported once from the legacy files into [its own storage](../storage/README.md)
and loaded from there at each later launch.

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/OdyDomain` | `OdyDomain` | Identities, tab values, the records of one context, invariants and typed edits. Imports Foundation, OrderedCollections and IdentifiedCollections only. |
| `ui/Sources/Ody/Features/Tabs` | `OdyApplication` | `TabStore`, its change values, queries and the window outline. |
| `ui/Sources/Ody/Features/Spaces` | `OdyApplication` | `ContextStores` and the ordered `SpaceDirectory`. |
| `ui/Sources/Ody/Features/Archive` | `OdyApplication` | Close groups, `ClosedTabs`, the undo interface and `WindowArchive`, the Library's reader. |
| `ui/Sources/Ody/Features/Archive/macOS` | `Ody` | `WindowUndoRegistrar`, over the window's AppKit undo manager. |
| `ui/Sources/Ody/LegacyBoundary` | `Ody` | The versioned import of the legacy files with its audit (`Import/`), and the candidate's assembly, storage adapter and rehearsal port. |

`swift-collections` and `swift-identified-collections` are pinned to exact
versions in `ui/Package.swift`.

## Records

A `Tab` embeds its `Content` values in order. A split is one tab with two to
four contents and a `TabLayout`; a plain tab has one content and no layout.
There is no table of contents to write to: `tabByContent` is derived from the
tabs, as `parentByItem` is derived from membership, and both are rebuilt and
compared on every load and every commit.

`ContextRecords` is everything one browser context holds: its Spaces, the
windows it recognizes, ordered membership by parent, folders, tabs, the
Archive and the records of [moves to or from another profile](../storage/README.md#moving-a-tab-to-another-profile).
A content's `session` is a `SessionLink`: the engine's tab session ID, the
window that held the page and the launch generation that wrote it, which the
[session matching](../storage/README.md#matching-restored-pages) reads. A parent is a container or a folder. The containers are a Space's
Favorites, a Space's pinned items, and one ordinary list for each Space and
window.

A Space is shared, or belongs to one window: a Blank Window's, a Little
window's or an incognito window's. A window has at most one Space of its own,
and then holds that Space's list and no other, Ody's own rule: the legacy model
gives such a window no view of shared Spaces either.

What a load or a commit refuses:

- an item with two parents, or one that no container reaches;
- a root whose Space is missing, whose window isn't recognized, or that names
  another window's Space;
- a window with two Spaces of its own;
- a folder outside pinned items, inside a managed folder, or deeper than seven
  levels, the legacy limit;
- a tab with a live link outside a managed folder, or one without inside it;
- a tab with no content or more than four, a split without a layout, a layout
  on a plain tab, or proportions that name another tab's content, are not
  positive or add up to more than one;
- an Archive entry whose content is open;
- an incognito context with a regular Space, an Archive or a transfer record,
  and a regular one with an incognito Space;
- a staged transfer whose hidden tab or contents use an ID that is open.

Proportions are sparse, as the legacy width factors are: a content left out
takes an equal part of what the others leave.

## Edits

`TabStore.commit` applies typed `TabEdit` values to a copy of the records,
validates the whole copy, and only then replaces the records, raises the
revision by one and publishes one `TabStoreChange` to every observer. A
rejected commit changes nothing and publishes nothing, whichever of its edits
failed. A commit that changes nothing keeps the revision.

A change lists the parents, tabs, contents, folders, Spaces and Archive entries
that differ, and the same difference as ordered record mutations for a later
writer. A title or address report is not structural, so a `WindowOutline`
tells from the change's parents whether it has to be read again.

Choices worth knowing:

- **Moves are whole.** `moveItems` moves every named item or none. The legacy
  tree moved what it could. Its index counts the list after the moved items are
  taken out.
- **Leaving a managed folder drops the live link**, as the legacy tree does. A
  plain tab can't enter one. The move's inverse is the one way back in: its
  `restoreItems` place carries the link, and the tab returns to the folder,
  to its position and to its link under the same tab ID. The restore is
  refused as `changedSince` when the folder lists that link again, and
  taking the inverse back moves the tab out and drops the link once more.
- **A folder's first name can be taken back.** `renameFolder` trims its text,
  keeps a named folder's name when the text is empty and calls an unnamed one
  "Untitled". No text makes a folder unnamed again, so the inverse of naming
  an unnamed folder is `unnameFolder`, which only an inverse issues.
- **Join keeps the receiving tab.** The joined tab's contents keep their IDs,
  the emptied tab is retired and the proportions start equal again.
  **Separate** keeps the content's ID and takes the new tab's ID from the
  caller. Moving a tab to another window's list keeps both IDs.
- **Replacing a shared item.** `replaceShared` puts a new tab in a pin's or
  Favorite's place and moves the original, whole, to an ordinary list.
- **A pin or Favorite keeps its saved address.** `reportPage` updates an
  ordinary content's address and title. On a pin or Favorite it updates the
  title only while the page is at the saved address.
- **An incognito context records no Archive entry.**
- **Inverses.** A change carries the edits that take it back when they are
  known: inserting, moving, reordering panes, renaming a Space, a tab or a
  folder, icons, layout and archiving. A move's inverse puts every moved item
  back in one `restoreItems` edit, because single moves in turn misplace
  items that were taken from one list. Joining, separating and removing
  carry none.
- **An inverse is guarded, not a snapshot.** It starts with an `expect` edit
  that names what the change left: the parent of an inserted tab or folder,
  the folder still empty and the tab with the same contents, the contents of a
  reordered tab, the place of each moved item, the value a rename, icon or
  layout set, a folder's name included. If any of that has changed since, from any window, the inverse
  is rejected as `changedSince`, with the revision and every newer edit
  untouched. A rejection names the kind and identity it checked, never a
  title.
- **A moved item's place** is its list and the side of each sibling it had
  there. Moving the item to another list, or past one of those siblings,
  changes it. A tab added to the list since, a sibling removed, siblings
  reordered on one side of it and anything in another list do not, so the
  inverse still applies beside them.

- **A commit can be refused by the storage.** With a journal attached, a
  commit that would change records is rejected as `storageBacklog` while too
  many writes wait and as `storageSuperseded` after a Restore. Removing a
  Space that an unresolved transfer names is rejected as `transferPending`.
- **A change lists what a writer needs.** The mutations of an Archive change
  start at the first entry that moved or differs, so the stored order follows
  a refiled entry.

Every commit validates all records and compares them with the previous ones,
so its cost grows with the context. That is accepted for the candidate and has
to be measured before it runs a real profile.

## Stores and the directory

`ContextStores` keeps one `TabStore` for each context: a profile's regular
context, and its incognito context while an incognito window is open. The
`SpaceDirectory` is the ordered list of shared Spaces with the context of
each. It holds references only, never a Space's name or contents, and never an
incognito context.

A Space has one owning context and, when shared, one directory entry that
names that context. The stores and the directory are checked together:

- at load, which throws on a context given twice, a reference that is
  repeated, private or names a Space its context doesn't hold, a shared Space
  that isn't listed under its own context, a Space ID held by two contexts,
  and a window with a Space of its own in two contexts;
- on every commit. Each store asks `ContextStores` to admit the records it is
  about to publish, so a commit that would break one of those rules is
  rejected as `directory` like any other invalid edit.

Adding or removing a shared Space therefore goes through
`ContextStores.addSpace` and `removeSpace`, which change the directory and the
store together and undo the directory change when the commit is rejected. The
same edits sent straight to a store are rejected, since the directory would
no longer match.

`ContextStores.directoryChanges()` publishes the directory to whoever follows
it, once for each change: a Space moved to another place, and a shared Space
added or removed once its commit is in. A move to the place the Space already
has, a Space that isn't listed and a rejected commit publish nothing.

An incognito store is made when its first window opens and ended when its last
window closes. Nothing of it is written anywhere.

## Closing, undo and reopen

`ClosedTabs` is one window's closed tabs, as the legacy `ClosedGroup` list is:
the last ten closes made from that window, in memory. A close archives the
tabs in one commit and keeps a group with each tab whole: its contents in
order, its layout, its parent, its index and the siblings it had. A closed pane
keeps its content, its place in the split and the split's layout.

A window closes only what it shows: a tab in a shared Space's Favorites or
pinned items, or in its own ordinary list, and for a window with a Space of
its own only that Space. Anything else is rejected as `scope`, so one window
can't file another window's tab under its own closes.

When pages have to close first, `record(_:in:named:focused:)` files the result
of a settled [closing group](../window-runtime/README.md#closing-pages): the
tabs that closed whole as one close, with the reopen handles the engine gave; a
pane lost from a split that stayed as a close of its own; and nothing when
every page stayed or was already closing for another request.

⌘Z and ⇧⌘T use that one record, as described under
[Undo](../undo/README.md). Undo takes all the group still holds; reopen takes
the newest item, and the press that takes a group's last item removes the undo
step. Whichever comes first consumes the record, so the other finds nothing
and nothing comes back twice.

The eleventh close drops the oldest group. Its undo step stays and that press
does nothing, as the Undo page records for Arc.

A tab comes back by an edit that checks today's records, not by restoring old
ones, so edits made meanwhile from any window stay:

- back to its parent, after the nearest sibling it had above that is still
  there, else at the top;
- to the top of the window's ordinary list for the shown Space when the parent
  is gone or can't take it;
- a closed pane back into its split only while the reopening window shows
  that split, by the rule a close follows. When the split is gone, full, or
  now in another window's list, the pane comes back as a tab of its own at
  the top of the reopening window's ordinary list and the other window's tab
  is left as it is. With no such list the close is kept;
- not at all when its content is open again, for example after a restore from
  the Library. The result names the tab that holds it, for the window to select.

A reopened tab leaves the Archive. The reopen handles given at the close, the
engine's closed-page sessions, are handed back once with the tabs they belong
to. They never leave memory.

`Reopened` is read from the commit that restored, not from the group:

- `restored` names the tabs that hold what came back, so a pane that could
  not rejoin its split names the new tab it landed in, not the split;
- `contents` lists the contents that came back, and handles and focus are
  given for those only;
- `alreadyOpen` names the tabs that hold contents which were open again;
- `kept` names what could not come back yet, for example a close in a context
  that has no Space left. Those items stay in the group, with their undo step,
  and come back on a later press.

Ody's own, as Arc always has a Space to return to: an undo that leaves part of
its close behind keeps its step. When none or only some of the group can come
back, the group keeps the rest and the step is an undo step again, under the
same name. The next ⌘Z retries it, ⇧⌘T reaches the same items, and whichever
takes the last one removes the step. What already came back is not restored
again.

A redo closes exactly what its undo restored: the same tabs, or the one pane.
It expects each of those tabs to hold the contents the undo left, so a tab
that gained a pane from another window meanwhile is left open and the redo
does nothing. Ody's own: a redo that does nothing leaves no step, where AppKit
would keep an empty one under the close's name. A close that came back over
several presses gets its redo step with the press that brings back the last of
it, and that redo closes all of it again as one group. Until then it has none,
and a group that ⇧⌘T finished has none, as after any ⇧⌘T.

`WindowUndoRegistrar` registers each step in its own undo group and removes a
consumed one with `removeAllActions(withTarget:)`, both as `ArcUndoManager`
does. AppKit ends a group when the application handles an event, so steps are
separate presses only when an event lies between them.

AppKit has already taken a step off the undo stack when its action runs, and
whatever that action registers goes on the redo stack. To keep a step the
registrar therefore registers one action that registers the step again, and
redoes it as soon as the undo has returned: at the manager's next checkpoint,
which an undo, a redo and `canRedo` each post before they read the stacks, or
on the next main-actor turn, whichever is first. The steps that were waiting to
be redone stay as they were. The undo manager doesn't retain a target, so the
registrar holds that action's until it has run. An undoable change registered
before the step is back clears it with everything else waiting to be redone,
as AppKit does for any new change, and the items are left to ⇧⌘T.

### The Archive and the Library

An Archive entry is one closed content, with the ID of that content. A legacy
tab and its content share an ID, so a converted entry keeps its favicon and its
Library row. A closed split is one group to undo and one entry for each pane
in the Library, as the legacy Archive lists them.

An entry keeps a renamed tab's name apart from its page's title. The row shows
the name, and Restore gives it to the new tab as its custom title. A tab that
was never renamed has none in its entry and comes back with the page's title
alone, which the page is free to change. A split's name belongs to the split,
so its panes' entries have none. Arc's stored Archive keeps an item's own title
beside its saved page title too; its Restore of a renamed row was not run, so
giving the name back is Ody's own until it is. The legacy Restore makes the
row's text the new tab's page title, which the next load replaces.

`WindowArchive` implements the Library's `ArchiveReader` over every regular
store. Restore puts the entry in a new tab at the top of an ordinary list: the
entry's own Space when it is shared, else the shown Space, else the context's
first Space. In a window with a Space of its own it is that Space's list. A
window the entry's context doesn't recognize restores nothing.

Its Space filters are the directory's order. Each window's reader follows the
directory's changes and every regular store's, and reads both again when the
directory is published or a store reports a changed Space or entry, until the
window closes.

Ody's own, and open:

- A removed Favorite is filed under its Space. The legacy Archive files it
  under no Space, and converted entries keep that.
- Restore doesn't apply link routing. Peek on an archived row is off while
  the Library shows the candidate's Archive: the legacy Peek would read and
  edit the legacy Archive, which those rows are not from. Both belong to the
  Peek and routing briefs, and how the Archive is finally presented to its
  own.

## Converting the legacy state

`LegacyImportPlanner` reads `SidebarState`, the saved window records and the
last session's tab associations, and returns the records of each context, the
directory, the saved windows, a mapping for every source record and a list of
issues. It writes nothing; [`LegacyImporter`](../storage/README.md#importing-the-legacy-files)
stores the plan once, in a new generation. The policy is the
[proposed conversion](../../decisions/persistence/README.md#proposed-legacy-conversion),
as brief 15 validated it on synthetic directories:

| Legacy | Candidate |
| --- | --- |
| A tab | A tab and a content with the tab's ID. |
| A split with two to four tabs | A tab with the split's ID; each child tab is a content with its ID, in pane order, with orientation, width factors, the split's name and icon. |
| A split with one tab | That tab alone. An empty split and one with more than four tabs are reported and left out. |
| A profile's Favorites | The first Space of the profile keeps their IDs and session links. Its other Spaces get copies with IDs derived from the tab and the Space, the same on every run. |
| A Space's pinned items | The Space's pinned root, folders and managed folders included. |
| A Space's unpinned tabs | One window's ordinary list each: the window whose last session held the tab, else the one that had it selected, else the one that showed it last, else the first window on that Space, else the first window. Another window that had the tab selected gets a copy. With no saved window they go to a fixed recoverable window ID. |
| A window's own sidebar | A Space scoped to that window. |
| The Archive | The context of the entry's Space, else the default profile's. |

A split's panes have no name or icon of their own in the candidate. A pane
that has one is reported as `paneNameDropped` with its ID and the value is
kept as an import attribute, as are a Space's theme and a live folder's
settings, so nothing is lost silently. A window's selection is carried into
its saved window record.

`LegacyImportAudit` counts the source tabs, splits, folders and Archive
entries against what was kept, copied and left unresolved, and compares each
kept record field by field and each list's order. The importer adds the
per-kind accounting and a comparison of what it wrote with the plan.

## The disposable configuration

Debug builds only. `CandidateConfiguration`, the activation and everything
under `Rehearsal/` compile under `#if DEBUG`; a release build has none of it,
ignores both variables and never builds the candidate.

| Variable | Effect |
| --- | --- |
| `ODY_MODEL=candidate` | Builds the candidate at launch. Honoured only with an explicit `ODY_DATA_DIRECTORY` that resolves outside Application Support; otherwise the launch is a standard one. |
| `ODY_MODEL_REHEARSAL=<file>` | With the candidate active, runs the file's steps after the windows are back and writes `<file>.report.json` beside it. The file is absolute or relative to the data directory and has to resolve inside it. |

Paths are compared after links are resolved, the last component included.
Application Support is the process's and the account's. A rehearsal file that
resolves outside the data directory, or can't be resolved, isn't run and the
log says so; a report path that resolves outside isn't written.

With the candidate active:

- the legacy sidebar, pages and files work as usual, on the legacy state;
- each window is recognized by the stores: a standard window in every regular
  store, a Blank or Little window with its own Space, an incognito window in
  its profile's incognito store;
- Library ▸ Archive reads `WindowArchive`, and its Restore and Delete edit the
  candidate. A restored tab is in the candidate only, so it doesn't appear in
  the sidebar;
- the candidate is saved to `Storage/` in the data directory, never to the
  legacy files. The next launch loads it from there and does not import again.

Nothing in the legacy UI edits the candidate yet, so the rehearsal file is how
edits reach it. It is a JSON array of steps, each an object with one key:
`commit` and `revert` (typed edits and a change's inverse; `"as"` names a
commit and `"of"` picks the commit to revert), `close`, `closeContent`,
`reopenLast`, `undo` and `redo` (through the window's own `ClosedTabs` and
undo manager), `restoreArchived` and `deleteArchived` (through the Library's
reader), `addSpace`, `removeSpace`, `moveSpace`, `openWindow`, `closeWindow`
and `snapshot`. The [runtime's steps](../window-runtime/README.md#exercising-it)
run from the same file, and `closeThroughRuntime` closes candidate tabs through
the window coordinator before it files them. Edits are written as `TabEdit` encodes. After `openWindow` the
strings `$window0`, `$space0` and `$profile0` stand for the new window,
counting from zero. The driver posts an application-defined event after each
step, so AppKit ends the step's undo group as it does after a key press.

The report lists the storage launch with the import's issues and audit, each step's revision,
rejection or result, the changes an observer received and how often the
directory was published, and for a snapshot the directory, every regular
store's records and outlines, and each window's Library rows, Space filters
and undo state. An incognito context is reported by counts only:
how many Spaces, tabs, contents and windows it holds, how many records a
change touched and how many tabs a reopen brought back. Its names, addresses
and reopen handles are never written: a close through the runtime gives the
number of handles and a rejection's reason, a name bound from an incognito
window is counted and not listed, and its window is written without the undo
label.

The legacy model's auto-archive sweep first runs at launch, after the
candidate was converted, and then every fifteen minutes. The candidate doesn't
follow the legacy model, so a tab the sweep archives stays open in the
candidate for that run. Use recent `viewedAt` dates in rehearsal data; the
launch order is not changed for the rehearsal.

Run it on a renamed copy of the bundle with its own data directory, never on
an Ody in use.

## Temporary adapters

The import, optional Archive reader, undo registration and disposable assembly
each have a separate removal condition. See the
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-2--tab-model)
and its [rehearsal code](../../decisions/migration/cleanup/README.md#all-phases--rehearsal-code) section.
