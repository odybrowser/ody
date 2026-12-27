# Storage and migration

> **Migration record.** These are the original briefs. See [Durable storage](../../../features/storage/README.md) for the implementation.

No writes to existing profiles during development. Validate recovery before enabling
the new store for existing installations.

Read [persistence and recovery](../../persistence/README.md) alongside [current
saved state](../../../features/saved-state/README.md). Trace
`SidebarPersistence.swift`, `SharedWindowsFeature/SessionRestorationClient.swift`
and `Features/Storage/macOS/RestoreDataController.swift`. Make each interruption
point reproducible. The [storage note](../../../features/storage/README.md)
describes what these briefs built and how to exercise it.

## 14 · GRDB writer and schema

**5–8 engineer-days** · After 07 · Extra high reasoning

**Scope** — OdyPersistence, context and application databases

Build versioned records and ordered writes. Advance durable revisions after commit.
Use memory-only private state. Keep current JSON as the production writer.

**Verify** — Interrupt a write, simulate an unwritable store and check retry.
Protect newer schemas. Verify private browsing writes no product records.

## 15 · Legacy conversion

**5–9 engineer-days** · After 08, 14 · Extra high reasoning

**Scope** — SidebarSnapshot, SidebarPersistence, window and profile records

Build a repeatable conversion into separate storage. Preserve all old files. Record
ID mappings for Favorites, shared tabs, splits, folders, undoable records and
archives.

**Verify** — Use synthetic legacy directories with conflicting selections and
missing profiles. Validate every source item and rerun without duplicates.

## 16 · Session reconciliation

**5–9 engineer-days** · After 10, 15 · Extra high reasoning

**Scope** — SessionRestorationClient, window records and browser restore batches

Associate sessions by context and content. Preserve unresolved mappings through
early writes. Keep one valid binding per page and reload missing destinations on
demand. Separate window registration from each browser’s restore batch.

**Verify** — Relaunch with empty, delayed, duplicate and wrong-profile results. A
user selection made during restore must win.

## 17 · Durable profile moves

**4–6 engineer-days** · After 11, 14 · Extra high reasoning

**Scope** — Move coordinator and context databases

Stage a hidden destination with new IDs, record a durable source decision and finish
publication idempotently. Block conflicting deletion. No private records in the
journal.

**Verify** — Interrupt before and after the durable decision. Restart twice and
check identity, cancellation, profile isolation and exactly one published
destination after commitment.

## 18 · Backups, closed windows and final flush

**4–6 engineer-days** · After 12, 13, 16, 17 · Extra high reasoning

**Scope** — RestoreDataController, backup retention and shutdown

Reconnect Restore Data and closed windows. Validate coordinated snapshots. Finish
the quit sequence with explicit handling of final-flush failure.

**Verify** — Restore a verified backup, reject a corrupt one, reopen a closed window
and exercise failed quit saves before engine shutdown.

Return to the [migration plan](../README.md).
