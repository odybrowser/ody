# Tab model candidate

Ody implementation notes. The [tab domain](../../decisions/domain/README.md)
describes the intended model and the [product model
briefs](../../decisions/migration/model/README.md) the work. This page records
what briefs 05–08 built, the choices made while building it, and how to run it.

The candidate is not what Ody runs on. `SidebarState` and `SidebarStore` are
still the only writers of `sidebar.json` and `windows.json`, and a standard
launch never builds the candidate. It exists in memory, in a disposable
configuration, seeded once from the legacy state.

## Where it lives

| Folder | Target | Holds |
| --- | --- | --- |
| `ui/Sources/OdyDomain` | `OdyDomain` | Identities, tab values, the records of one context, invariants and typed edits. Imports Foundation, OrderedCollections and IdentifiedCollections only. |
| `ui/Sources/Ody/Features/Tabs` | `OdyApplication` | `TabStore`, its change values, queries and the window outline. |
| `ui/Sources/Ody/Features/Spaces` | `OdyApplication` | `ContextStores` and the ordered `SpaceDirectory`. |
| `ui/Sources/Ody/Features/Archive` | `OdyApplication` | Close groups, `ClosedTabs`, the undo interface and `WindowArchive`, the Library's reader. |
| `ui/Sources/Ody/Features/Archive/macOS` | `Ody` | `WindowUndoRegistrar`, over the window's AppKit undo manager. |
| `ui/Sources/Ody/LegacyBoundary` | `Ody` | The one-way converter from the legacy state, its audit, and the candidate's assembly and rehearsal port. |

`swift-collections` and `swift-identified-collections` are pinned to exact
versions in `ui/Package.swift`.

## Records

A `Tab` embeds its `Content` values in order. A split is one tab with two to
four contents and a `TabLayout`; a plain tab has one content and no layout.
There is no table of contents to write to: `tabByContent` is derived from the
tabs, as `parentByItem` is derived from membership, and both are rebuilt and
compared on every load and every commit.

`ContextRecords` is everything one browser context holds: its Spaces, the
windows it recognizes, ordered membership by parent, folders, tabs and the
Archive. A parent is a container or a folder. The containers are a Space's
Favorites, a Space's pinned items, and one ordinary list for each Space and
window.

A Space is shared, or belongs to one window: a Blank Window's, a Little
window's or an incognito window's. A window with a Space of its own holds that
Space's list and no other, Ody's own rule: the legacy model gives such a window
no view of shared Spaces either.

What a load or a commit refuses:

- an item with two parents, or one that no container reaches;
- a root whose Space is missing, whose window isn't recognized, or that names
  another window's Space;
- a folder outside pinned items, inside a managed folder, or deeper than seven
  levels, the legacy limit;
- a tab with a live link outside a managed folder, or one without inside it;
- a tab with no content or more than four, a split without a layout, a layout
  on a plain tab, or proportions that name another tab's content, are not
  positive or add up to more than one;
- an Archive entry whose content is open;
- an incognito context with a regular Space or an Archive, and a regular one
  with an incognito Space.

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
  plain tab can't enter one.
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
  known: inserting, moving, renaming, icons, layout and archiving. A move's
  inverse puts every moved item back in one `restoreItems` edit, because
  single moves in turn misplace items that were taken from one list.

Every commit validates all records and compares them with the previous ones,
so its cost grows with the context. That is accepted for the candidate and has
to be measured before it runs a real profile.

## Stores and the directory

`ContextStores` keeps one `TabStore` for each context: a profile's regular
context, and its incognito context while an incognito window is open. The
`SpaceDirectory` is the ordered list of shared Spaces with the context of
each. It holds references only, never a Space's name or contents, and never an
incognito context. `directoryViolations` reports a reference that is repeated,
private or unknown, and a shared Space that is not listed.

An incognito store is made when its first window opens and ended when its last
window closes. Nothing of it is written anywhere.

## Closing, undo and reopen

`ClosedTabs` is one window's closed tabs, as the legacy `ClosedGroup` list is:
the last ten closes made from that window, in memory. A close archives the
tabs in one commit and keeps a group with each tab whole: its contents in
order, its layout, its parent, its index and the siblings it had. A closed pane
keeps its content, its place in the split and the split's layout.

⌘Z and ⇧⌘T use that one record, as described under
[Undo](../undo/README.md). Undo takes the whole group; reopen takes the newest
item, and the press that takes a group's last item removes the undo step.
Whichever comes first consumes the record, so the other finds nothing and
nothing comes back twice. A redo closes the same tabs again.

A tab comes back by an edit that checks today's records, not by restoring old
ones, so edits made meanwhile from any window stay:

- back to its parent, after the nearest sibling it had above that is still
  there, else at the top;
- to the top of the window's ordinary list for the shown Space when the parent
  is gone or can't take it;
- not at all when its content is open again, for example after a restore from
  the Library. The result names the tab that holds it, for the window to select.

A reopened tab leaves the Archive. The reopen handles given at the close, the
engine's closed-page sessions, are handed back once with the tabs they belong
to. They never leave memory.

`WindowUndoRegistrar` registers each step in its own undo group and removes a
consumed one with `removeAllActions(withTarget:)`, both as `ArcUndoManager`
does. As there, a removed step leaves an empty group, so Edit ▸ Undo stays
enabled for one press that does nothing.

### The Archive and the Library

An Archive entry is one closed content, with the ID of that content. A legacy
tab and its content share an ID, so a converted entry keeps its favicon and its
Library row. A closed split is one group to undo and one entry for each pane
in the Library, as the legacy Archive lists them.

`WindowArchive` implements the Library's `ArchiveReader` over every regular
store. Restore puts the entry in a new tab at the top of an ordinary list: the
entry's own Space when it is shared, else the shown Space, else the context's
first Space. In a window with a Space of its own it is that Space's list. A
window the entry's context doesn't recognize restores nothing.

Ody's own, and open:

- A removed Favorite is filed under its Space. The legacy Archive files it
  under no Space, and converted entries keep that.
- Restore doesn't apply link routing, and Peek on an archived row still reads
  the legacy Archive. Both belong to the Peek and routing briefs.

## Converting the legacy state

`LegacyContextConverter` reads `SidebarState`, the saved window records and
the last session's tab associations, and returns the records of each context,
the directory, and a list of issues. It writes nothing. The policy is the
[proposed conversion](../../decisions/persistence/README.md#proposed-legacy-conversion),
still to be validated by brief 15:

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

A split's panes have no name or icon of their own in the candidate; a pane
that has one is reported. Space themes, a live folder's hidden pull requests
and filters, and per-window selection stay with the legacy model until their
briefs.

`LegacyConversionAudit` counts the source tabs, splits, folders and Archive
entries against what was kept, copied and left unresolved, and compares each
kept record field by field and each list's order.

## The disposable configuration

| Variable | Effect |
| --- | --- |
| `ODY_MODEL=candidate` | Builds the candidate at launch. Honoured only with an explicit `ODY_DATA_DIRECTORY` outside Application Support; otherwise the launch is a standard one. |
| `ODY_MODEL_REHEARSAL=<file>` | With the candidate active, runs the file's steps after the windows are back and writes `<file>.report.json` beside it. |

With the candidate active:

- the legacy sidebar, pages and files work as usual, on the legacy state;
- each window is recognized by the stores: a standard window in every regular
  store, a Blank or Little window with its own Space, an incognito window in
  its profile's incognito store;
- Library ▸ Archive reads `WindowArchive`, and its Restore and Delete edit the
  candidate. A restored tab is in the candidate only, so it doesn't appear in
  the sidebar;
- nothing of the candidate is saved. The next launch converts again.

Nothing in the legacy UI edits the candidate yet, so the rehearsal file is how
edits reach it. It is a JSON array of steps, each an object with one key:
`commit` and `revert` (typed edits and the last change's inverse), `close`,
`closeContent`, `reopenLast`, `undo` and `redo` (through the window's own
`ClosedTabs` and undo manager), `restoreArchived` and `deleteArchived` (through
the Library's reader), `addSpace`, `removeSpace`, `moveSpace`, `openWindow`,
`closeWindow` and `snapshot`. Edits are written as `TabEdit` encodes. After
`openWindow` the strings `$window0`, `$space0` and `$profile0` stand for the
new window, counting from zero.

The report lists the conversion's issues and audit, each step's revision,
rejection or result, the changes an observer received, and for a snapshot the
directory, every store's records and outlines, and each window's Library rows
and undo state.

Run it on a renamed copy of the bundle with its own data directory, never on
an Ody in use.

## Temporary adapters

| Adapter | Why it exists | Removed by |
| --- | --- | --- |
| `LegacyTabConverter`, `LegacyContextConverter`, `LegacyContextBuilder`, `LegacyWindowChoice`, `DerivedIdentifier`, `LegacyConversionAudit` | Seed the candidate without a store on disk. | Brief 15, which replaces them with the versioned import and keeps the audit's checks. |
| `CandidateConfiguration`, `CandidateModel`, `CandidateWindow` | Assemble the candidate beside the legacy model. | Brief 39, when the application assembly selects one model; gone by 41. |
| `Rehearsal/` | Drive edits while no UI does. | The presentation briefs, 22–24, as rows and commands reach the store; gone by 39. |
| `LibraryWindowHost.reader` and the `archive` parameter of `WindowModel` and `BrowserWindowController` | Hand the Library the new reader only when the candidate is active. | Brief 41, with `LibraryWindowHost`. |
| `ArcUndoManager` beside `WindowUndoRegistrar` on one undo manager | The legacy steps still register there. | The brief that moves each remaining step; `ArcUndoManager` goes in 41. |
