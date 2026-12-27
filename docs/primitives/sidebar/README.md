# Profiles, Spaces and the shared records

When a contributor changes the order of a row, which other windows and
Spaces should see the change? Look at the item’s container. The window
drawing the row tells you only where the edit began.

## A profile and its contexts

A profile and a browsing mode make a **context**, named by a `ContextID`.
The engine owns the profile list and visible names. ODK resolves a context
to a [BrowserContext](../../reference/browser/README.md#browserapplication).
Regular and incognito browsing can use the same profile ID. A profile
ID alone cannot tell you which context to use.

Each context has one [TabStore][records] holding its `ContextRecords`. A
`Space` carries its own ID and name and belongs to the context whose store
holds it. Several Spaces can use the same profile. A Space groups items
for the user, while the context determines which engine data and services
a page can use.

## Containers decide visibility

Suppose two shared Spaces, Work and Research, use one profile, and windows
A and B are open. The containers below are [ContainerKey][tree] values in
one store.

```text
Work
  favorites(Work) ───── Favorites
  pinned(Work) ──────── Pinned
  ordinary(Work, A) ─── Window A's tabs
  ordinary(Work, B) ─── Window B's tabs
Research
  favorites(Research) ─ Favorites
  pinned(Research) ──── Pinned
  ordinary(Research, A)
  ordinary(Research, B)
```

Two regular windows on Work show the same Favorites and pinned items.
Reordering Work’s pinned items leaves Research’s pinned order alone. Each
window has its own ordinary list for the Space, so a tab opened in A is
not a row in B.

A standalone, incognito or Little window has a Space of its own and shows
only that Space's ordinary list. Check [`WindowRecords.ownSpace`][scope]
before assuming a pinned container is shown.

## How the records represent an item

An item is a tab or a folder. [Membership][membership] lists the items of
each parent in order, and a parent is a container or a folder. A split is
one tab with several contents, so nothing sits between a pane and its tab
except the tab itself.

| Question | Lookup |
| --- | --- |
| Which tab holds this content? | `records.tab(holding: content)` returns `nil` for a content that is gone. |
| Which container does it belong to? | `records.root(of: content)` walks the parent chain. |
| Which profile owns this content? | `records.profile(of: content)` is the profile of the store that holds it. |
| May this Space select it? | `records.isSelectable(content, in: space)` checks that it belongs to that Space. |

Here `records` is a window's [`WindowRecords`][scope], which looks in the
stores that window can see. Looking only at the currently shown Space can
produce the wrong answer after a move.

## Changing the records

The records are values. Editing a copy of a `Tab` in a view does not
update the store. Send a command to the feature that owns it and
[commit an edit](../../programming/state/README.mdx) to the store. The
application reconciles the open windows after the change.

To decide which page a command should target, continue to
[selection and presentation](../windows/README.md).

[records]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/TabStore.swift
[tree]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Tabs/Item.swift
[scope]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/WindowRecords.swift
[membership]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Records/ContextRecords.swift
