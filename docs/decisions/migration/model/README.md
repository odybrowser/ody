# Product model

> **Migration record.** These are the original briefs. See [Tab model](../../../features/tab-model/README.md) for the implementation.

Develop the new store on disposable data. Legacy readers provide one-way projections
until the switch.

Follow the [tab domain](../../domain/README.md). Compare
`ui/Sources/Ody/SidebarState.swift` and `BaseModels/SidebarSplitViewData.swift` with
the new values. Check [undo](../../../features/undo/README.md) and [Split
View](../../../features/split-view/README.md) before changing their inputs.

The [tab model](../../../features/tab-model/README.md) note records what
these briefs built and the disposable configuration that ran it until brief
40 made it the model Ody runs on.

## 05 · Typed identity and embedded content

**4–6 engineer-days** · After 01 · High reasoning

**Scope** — OdyDomain, SidebarTab, SidebarSplitViewData

Add typed IDs, OrderedCollections and IdentifiedCollections. Embed content records
in a tab. Use a read-only converter for existing splits.

**Verify** — Compare a single tab and a four-pane split. Confirm order, saved
addresses and width mapping.

## 06 · Scoped store and outlines

**5–8 engineer-days** · After 05 · Extra high reasoning

**Scope** — SidebarState, folders, context stores and Space directory

Create Space-owned roots and ordinary lists per window. Rebuild reverse indexes from
authoritative membership. Keep the directory reference-only.

**Verify** — Show one Space in two windows and a second Space in the same profile.
Verify isolation, folder depth and private context exclusion.

## 07 · Mutations and projections

**4–6 engineer-days** · After 06 · Extra high reasoning

**Scope** — SidebarStore edit path, tab commands and queries

Commit logical edits with revisions and changes for observers. The active model is
the sole writer. Exercise the new path in a disposable app configuration.

**Verify** — Move groups, join and separate content, reject cycles and verify a
title change leaves outline order intact.

## 08 · Archive, undo and reopen

**5–9 engineer-days** · After 07 · Extra high reasoning

**Scope** — ClosedPage, Archive, undo manager, Library archive adapter

Capture the original membership, ordered contents and reopen handles in a close
group. Route undo and reopen through that group once. Register native undo actions
in `macOS/`. Replace the pilot’s Archive reader when the new store is active.

**Verify** — Archive a split, reopen it and verify undo cannot duplicate it. Repeat
in reverse order. Preserve an unrelated edit in a second window.

Return to the [migration plan](../README.md).
