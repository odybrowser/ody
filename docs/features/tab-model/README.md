# Tab model

One `TabStore` per context owns Spaces, folders, tabs and the Archive.
The [tab composition guide](../../decisions/tab-composition/README.mdx)
shows how a split fits this model. [Storage](../storage/README.md) persists
regular records. `SidebarState` retired with the previous writer. Its file
format survives in the [legacy importer](#converting-the-legacy-state).

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/OdyIdentity` | `OdyIdentity` | `Identifier`, the typed IDs, `ContextID` and the session IDs. Imports Foundation only. |
| `ui/Sources/OdyDomain` | `OdyDomain` | Tab values, the records of one context, invariants and typed edits. Imports Foundation, `OdyIdentity`, OrderedCollections and IdentifiedCollections only. |
| `ui/Sources/Ody/Features/Tabs` | `OdyApplication` | `TabStore`, its change values, queries and the window outline, `TabEditing`, a window's edits of a tab's icon, name, pin and Favorite, `TabDuplication`, what a tab's copy holds and where it goes, and `SavedAddresses`, the reset of a pinned tab or a Favorite to its address. |
| `ui/Sources/Ody/Features/Spaces` | `OdyApplication` | `ContextStores` and the ordered `SpaceDirectory`. |
| `ui/Sources/Ody/Features/Archive` | `OdyApplication` | Close groups, `ClosedTabs`, the undo interface, `WindowArchive`, the Library's reader, and `AutoArchive` with its `AutoArchiveHost`. |
| `ui/Sources/Ody/Features/Archive/macOS` | `Ody` | `WindowUndoRegistrar`, over the window's AppKit undo manager, and `StoreAutoArchiveHost`, the open windows and live pages the sweep asks about. |
| `ui/Sources/Ody/Features/LegacyImport/macOS` | `Ody` | The versioned import of the legacy files with its reader, plan and audit. |

`swift-collections` and `swift-identified-collections` are pinned to exact
versions in `ui/Package.swift`. `OdyDomain` stays one target for the values,
records and edits, and the identifiers moved to `OdyIdentity` in Phase 14
with their names, coding and access unchanged: the
[domain modules decision](../../decisions/domain-modules/README.md) has the
consumers, the splits that were considered and what moved.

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
so its cost grows with the context. It has not been measured on a large
profile.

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
every page stayed or was already closing for another request. A page that
closed without being asked files nothing either: its tab or pane is archived
and stays out of the window's closes, as in Arc.

Undo of a close that took several tabs selects the one that had the focus
and otherwise leaves the selection where it is, as the legacy group undo did.
A single tab brought back is selected.

⇧⌘T walks one stack per window, `TabClosing.stack`, of what that window
closed: a close group or a closed Peek, each named by its identity. `ClosedTabs`
notes a group when it is pushed and `WindowPeeks` notes a Peek when it is
remembered, so a split is one entry and a Peek has one. An entry whose group
was undone or emptied, or whose Peek is gone, is skipped and dropped. A group
with items left goes back on top after each press.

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
to, each for its own content. The window stages them with the coordinator as
[reopen handles](../window-runtime/README.md#reopen-handles), and a content's
handle goes to the engine when its page is first made: at once for the tab
that is selected and for every pane of a selected split, and at its first
activation for a tab that came back as a row. So every tab of a group and
every pane of a split comes back with its history where the engine still has
it, not only the one that had the focus.

A handle is used once. One that was not used goes with its tab into the next
close of it, by ⌘W or by a redo, and is dropped when the tab leaves its
context another way: to the Library, to another profile, or with its Space.
Handles never leave memory. A tab that was not activated before a relaunch
loads its saved address, as does one whose handle the engine no longer has.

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

A redo checks that its edit would be accepted, then has the engine close the
pages its undo made before it archives their tabs, so the close it files holds
their handles and the handles of the tabs that were never activated, and the
next undo brings the history back. Ody's own, as Arc's redo was not traced for
this: before, the redo archived the records and the pages were dropped without
a closed session, so a second undo loaded the saved address. The pages close
as pages no window holds, so a "Leave site?" of one is accepted, as the drop
never asked. A handle arrives after the redo's step is filed and joins its
group then. An undo pressed before it has arrived loads the saved address.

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
registrar holds that action's until it has run.

The registrar brings a waiting step back before it registers a step of its own
or opens a group for one, so a close that settles between the press and the
next turn lands above the kept step and both stay: the newer change is undone
first and the retry after it. Before, that registration cleared the kept step
with everything else waiting to be redone. An undoable change that something
else registers on the window's undo manager in that time still clears it, as
AppKit does for any new change, and the items are left to ⇧⌘T.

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
window closes. The set of stores is read again with each directory change and
when a followed store ends, so a profile created or deleted while the window
is open is followed or let go, with one subscription per store.

`destination(of:preferring:)` is the one rule for where an entry returns: a
preferred Space first, then the entry's own, the shown one and the context's
first, each only if it is a Space of the entry's own store that this window
lists. Restore in the Library and Expand on a Peek over an entry both use
it.

Ody's own, and open:

- A removed Favorite is filed under its Space. The legacy Archive files it
  under no Space, and converted entries keep that.
- Restore doesn't apply link routing.

### Automatic archiving

`AutoArchive` runs the two sweeps: unpinned tabs at launch and every 15
minutes, Little windows a second after launch and every 300 seconds. It
builds into `OdyApplication` since Phase 13B. The
[sidebar note](../sidebar/README.md#automatic-archiving) has what the user
sees and the [Little Ody note](../little-ody/README.md#saved-state) the
window's side.

It reads the stores, the profile's interval and the storage's freeze itself,
and asks `AutoArchiveHost` for what only the running windows know.

| Asked of the host | Answered by `StoreAutoArchiveHost` with |
| --- | --- |
| `presented` | Every content some open window presents, a split's other panes included |
| `isLive(_:in:)` | Whether the coordinator has a page for the content, in any window |
| `close(_:in:finish:)` | `WindowCoordinator.close`, one closing group for the tab, which answers one `ClosingResult` |
| `archiveLittleWindows(where:)` | Each Little window's tabs as `LittleIdleTab` values, and its pages archived when the rule passed in says so |

The rules the sweep keeps:

- Nothing is read or written once the storage is frozen for a quit.
- A tab of a shared Space's ordinary list is due when it was last viewed
  longer ago than its profile's interval and no window presents any of its
  contents. A tab without a date, and a tab some window presents, is stamped
  with the sweep's time and not archived.
- A due tab without a live page is archived at once. One with a live page
  is closed first, and archived only when every page closed. A tab with a
  page that stayed after its "Leave site?" is stamped with the time of that
  answer, so it is due again one interval later and not at the next sweep. A
  tab whose page was already closing for someone else is left as it was, and
  the next sweep reads it again.
- A Little window is archived when every tab was last active before its
  interval and none is live and in use. The host reports a page that is
  audible, or has the camera or the microphone on, as in use.

The host answers the Little sweep window by window, so a window's tabs are
read after the windows before it were archived, as they were when the loop
stood in one native file.

The stamp at the answer is the rule the sidebar note gives. The engine brings
an asking page forward before its prompt, and showing a tab stamps it too, so
the sweep's own stamp is what holds when the page could not be shown, and
whatever the window did with the selection meanwhile. Before, the sweep
stamped nothing for a kept tab and a page that was not selected was asked
again 15 minutes later.

## Converting the legacy state

`LegacyImportPlanner` reads the legacy sidebar, the saved window records and the
last session's tab associations, and returns the records of each context, the
directory, the saved windows, a mapping for every source record and a list of
issues. It writes nothing; [`LegacyImporter`](../storage/README.md#importing-the-legacy-files)
stores the plan once, in a new generation. The policy is the
[original conversion design](../../decisions/persistence/README.md#proposed-legacy-conversion),
as brief 15 validated it on synthetic directories:

| Legacy | Now |
| --- | --- |
| A tab | A tab and a content with the tab's ID. |
| A split with two to four tabs | A tab with the split's ID; each child tab is a content with its ID, in pane order, with orientation, width factors, the split's name and icon. |
| A split with one tab | That tab alone. An empty split and one with more than four tabs are reported and left out. |
| A profile's Favorites | The first Space of the profile keeps their IDs and session links. Its other Spaces get copies with IDs derived from the tab and the Space, the same on every run. |
| A Space's pinned items | The Space's pinned root, folders and managed folders included. |
| A Space's unpinned tabs | One window's ordinary list each: the window whose last session held the tab, else the one that had it selected, else the one that showed it last, else the first window on that Space, else the first window. Another window that had the tab selected gets a copy. With no saved window they go to a fixed recoverable window ID. |
| A window's own sidebar | A Space scoped to that window. |
| The Archive | The context of the entry's Space, else the default profile's. |

A split's panes have no name or icon of their own. A pane
that has one is reported as `paneNameDropped` with its ID and the value is
kept as an import attribute, as are a Space's theme and a live folder's
settings, so nothing is lost silently. A window's selection is carried into
its saved window record.

`LegacyImportAudit` counts the source tabs, splits, folders and Archive
entries against what was kept, copied and left unresolved, and compares each
kept record field by field and each list's order. The importer adds the
per-kind accounting and a comparison of what it wrote with the plan.

## The disposable configuration

Until brief 40 the model ran only in debug builds, beside the legacy one,
behind `ODY_MODEL=candidate` and a data directory outside Application Support.
A JSON file named by `ODY_MODEL_REHEARSAL` drove typed edits, closes, undo,
Archive actions and Space and window changes through the stores and wrote a
report, with an incognito context reported by counts only. That is how briefs
05–39 were checked without real input.

Brief 40 made the stores the launch path and brief 41 removed the
configuration, the driver and the report. Neither variable is read now. The
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-2--tab-model)
records each removal.
