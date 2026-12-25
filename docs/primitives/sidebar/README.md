# Profiles, Spaces and the sidebar tree

When a contributor changes the order of a row, which other windows and
Spaces should see the change? Look at the item’s root. The window drawing
the row tells you only where the edit began.

## A profile and its contexts

A [SidebarProfile][records] identifies a profile in the app. The engine
owns the profile list and visible names. ODK resolves a profile ID and a
browsing mode to a [BrowserContext](../../reference/browser/README.md#browserapplication).
Regular and incognito browsing can use the same profile ID. A profile
ID alone cannot tell you which context to use.

A `SidebarSpace` carries its own ID, name and profile ID. Several Spaces
can use the same profile. A Space groups items for the user, while the
context determines which engine data and services a page can use.

## Roots decide visibility

Suppose two global Spaces, Work and Research, use one profile. The roots
below are logical references into one [SidebarTree][tree].

```text
Profile
  favoritesRootID ── Favorites
Work
  pinnedRootID ───── Pinned
  unpinnedRootID ─── Ordinary
Research
  pinnedRootID ───── Pinned
  unpinnedRootID ─── Ordinary
```

A Favorite is available in both Spaces. Reordering Work’s pinned items
leaves Research’s pinned order alone. Two standard global windows on Work
share its ordinary list, even though they can select different tabs.

A standalone, incognito or Little window has a separate container keyed
by its window ID. A Space in a window’s own sidebar can lack a pinned root.
Check [the window’s scope][scope] before assuming a root exists.

## How the tree represents an item

[SidebarItem][tree] stores an ID, an optional parent, an ordered list of
children and a kind. The kind can be a container, a folder, a split or
a tab. A folder or split can sit between a tab and its root.

| Question | Lookup |
| --- | --- |
| Is this item a tab? | `state.tree.tab(id)` returns `nil` for other kinds and missing IDs. |
| Which root does it belong to? | `state.tree.rootID(of: id)` walks the parent chain. |
| Which profile owns this tab? | `state.profile(containing: id)` resolves a Favorites root or the enclosing Space’s profile. |
| May this Space select it? | `state.isSelectable(id, in: spaceID)` checks membership and available Favorites. |

These [membership rules][membership] prevent a common mistake. A Favorite
can have a profile without having a containing Space. Looking only at the
currently selected Space can produce the wrong answer after a move.

## Changing the tree

The records are values. Editing a copy of a `SidebarTab` in a view does
not update the tree. Route a command through the window model and use a
state operation inside [SidebarStore.edit](../../programming/state/README.mdx).
The store reconciles the open windows after the change.

To decide which page a command should target, continue to
[selection and presentation](../windows/README.md).

[records]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarState.swift#L63-L142
[tree]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarState.swift#L197-L259
[scope]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L244-L247
[membership]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarState.swift#L494-L509
