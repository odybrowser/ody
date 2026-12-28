# Tab domain

This design record explains the original responsibilities and constraints.
See [tab records and edits](../../features/tab-model/README.md) for the implementation.

The [product vocabulary](../vocabulary/README.md) distinguishes tabs from content.
A tab is the unit a person organizes. A destination within it has its own
identity. ODK owns the page that can display that destination.

## One store per browser context

A browser context identifies a profile and browsing mode. Its tab store owns
each Space for that Space's lifetime. The application orders references to
Spaces across eligible stores. It routes an edit back to the owning store.
A Space cannot change profile through a field assignment.

| Container key | Shared by | Allowed members |
| --- | --- | --- |
| `favorites(SpaceID)` | Windows showing the Space | Tabs |
| `pinned(SpaceID)` | Windows showing the Space | Tabs and folders |
| `ordinary(SpaceID, WindowID)` | One window in that Space | Tabs |

Create ordinary lists on demand. A switch away and back preserves the
window's list. Private windows use memory-only private data and an ordinary
list. Keep private Spaces out of the regular directory. Preserve restricted
surfaces such as Little Ody without granting them global sidebar access.

## Embedded content

A tab stores `contents: IdentifiedArrayOf<Content>` in display order. Each
element has a stable `ContentID`. A web destination holds its saved address,
title, mute setting and optional navigation-session association. The tab owns
custom title and icon, creation and viewing dates, and committed layout.
A split remains one tab even when several of its pages are unloaded.

```text
tabs[T1]  Trip
          ├─ contents[C1]  Map
          └─ contents[C2]  Timetable

tabByContent[C1] → T1
tabByContent[C2] → T1
```

Use dictionaries keyed by typed IDs for tabs, folders and Spaces. Each
container or folder has an ordered set of item IDs. An item is a tab or a
folder. Rebuild `parentByItem` and `tabByContent` from those forward records
when loading. Keep the indexes in sync inside the same edit. There is no
second independently writable content dictionary.

Use distinct types for profile, context, Space, window, folder, tab, content,
page, pane and Archive entry IDs. Preserve existing product UUIDs where their
meaning survives. Keep engine session identifiers in their own types. A
closed-page handle expires at quit. It cannot identify a destination on disk.

## Edits and invariants

The store accepts typed commands and exposes queries for records, membership,
ownership and a window's outline. Validate the proposed edit and commit it
synchronously on the main actor. A rejected edit leaves the model, indexes
and revision unchanged. A successful compound edit publishes one revision.
It identifies changed parents, tabs, destinations and removals, with ordered
persistence changes and an optional inverse. Query results are immediately
current even when observers run later.

Check these properties at the end of every accepted edit and on load.

- Every active item has one parent and a path to one valid root. Every root
  belongs to a Space in this context. A window root needs a recognized live
  or recoverable window ID.
- Every active destination belongs to one tab. Every active tab has at least
  one destination. Represent pending creation separately. Keep the current
  four-pane limit as a product rule.
- Folder paths are acyclic and at most seven folders deep. Validate the depth
  of the entire subtree and respect managed live-folder restrictions.
- Sibling IDs are unique. Both reverse indexes agree with the records.
  Selection and live-page references stay outside this model.

| Operation | Identity and membership |
| --- | --- |
| Navigate, rename, pin or reorder | Preserve tab and content IDs. Derive pin and Favorite status from the root. |
| Join two ordinary tabs | Keep the receiving tab, move the embedded contents and retire the emptied tab. |
| Separate C2 from Trip | Give C2 a new tab, preserve C2 and its page, and change the reverse index. A late title for C2 now updates its new tab. |
| Close a pane | Remove its content after approval. Retain the tab with a single remaining destination. Closing the last follows the tab's close policy. |
| Duplicate | Allocate new tab and content IDs. Never point two destinations at one live page. |
| Change windows in one context | Move ordinary membership when requested. A shared page handoff alone leaves membership unchanged. |
| Change profiles | Recreate the ordered contents with fresh identities. Follow the [durable move protocol](../persistence/README.md#cross-profile-moves). |

For the [Arc-style split gesture](../../features/split-view/README.md) that
takes a pin or Favorite into a new ordinary split, keep a replacement at the
shared location with fresh identities. Move the original destination and its
live page into the split where possible. Apply these changes together.

## Saved destinations and undo

For an ordinary tab, committed navigation normally updates the saved address.
For a pin or Favorite, navigating away preserves its reset address. Toolbars
can show the live address while the sidebar keeps the saved destination.
A custom tab name survives page title changes.

Keep [undo and reopen](../../features/undo/README.md) on one close group per
initiating window. A split closed as a whole is one recoverable item. Undo
applies the remaining inverse after validating current membership. Reopening
consumes the same record. If another window has edited unrelated items, keep
those edits. Reject an incompatible inverse without overwriting newer state.
Never restore a whole context snapshot to undo a single command.

## One module

The values, records and edits on this page are one SwiftPM target,
`OdyDomain`. The [domain modules decision](../domain-modules/README.md)
measured its consumers and kept it whole. `ContextRecords` and `TabEdit`
stay in one module so that an edit remains the only way to change a context.
The identities are the target under it, `OdyIdentity`, since Phase 14, so
that a feature which names a page or a tab can build without the records.
