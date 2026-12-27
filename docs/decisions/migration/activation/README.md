# Switch and retire

> **Migration record.** These are the original briefs. The candidate launch flags have been removed. See [Store-backed application](../../../features/store-shell/README.md) for the implementation.

Keep production activation behind a single readiness decision. Preserve the original
input data and a rollback path.

Review the [recovery contract](../../persistence/README.md) and [quit
sequence](../../lifecycle/README.md#quitting-safely). Include every supported window
kind and launch path. Use synthetic legacy data and a renamed bundle with isolated
storage.

The [store-backed application](../../../features/store-shell/README.md) note
records what these briefs built, what the rehearsals showed, what brief 41
retired and what it kept.

## 39 · Full candidate rehearsal

**5–8 engineer-days** · After 04, 18, 21, 24–38 · Extra high reasoning

**Scope** — Application assembly, migration selection and isolated QA

Exercise the complete new implementation on disposable copies. Include any required
ODK fixes. Keep one authoritative writer. Verify migration and rollback before
activation.

**Verify** — Build live and stub. Exercise cold start, upgrade, crash, restart,
private windows, multi-window ownership and all migrated feature checks. Block
activation on any unresolved quit or recovery failure.

## 40 · Activate migrated storage

**3–5 engineer-days** · After 39 · Extra high reasoning

**Scope** — Startup format selection and recovery UI

Select the validated new generation atomically and prevent legacy writes. Keep the
original snapshots. Require a supported forward recovery path after new edits.

**Verify** — Interrupt before and after activation. Reopen repeatedly and confirm no
repeated import or silent fallback to stale JSON.

## 41 · Remove compatibility code

**4–7 engineer-days** · After 40 · Extra high reasoning

**Scope** — WindowModel, SidebarStore, old writable tree and temporary adapters

Retire remaining legacy owners. Keep versioned import and recovery readers. Review
dependency direction, file size and resource packaging.

**Verify** — Reconcile every item in the [migration cleanup checklist](../cleanup/README.md).
Repeat both builds and the isolated live regression pass. Verify no residual
production dependency on the old owners.

Return to the [migration plan](../README.md).
