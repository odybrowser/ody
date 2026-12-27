# Application migration plan

This plan covers the [application layer](../application/README.md), including
native UI, product state, persistence and engine integration. Start with
[Downloads](pilot/README.md). It exercises application ownership, asynchronous
events, multiple windows and native rendering without changing tab storage.

## Work and estimates

The numbers below identify proposed pull requests. Each brief identifies
its prerequisites, scope, intended change and verification. High and extra
high are suggested reasoning levels for assisted implementation. The latter
applies especially to ownership, data loss and asynchronous failure cases.

| Briefs | Phase | Engineer-days | Completion criterion |
| --- | --- | --- | --- |
| 01–04 | [Pilot and foundations](pilot/README.md) | 9–17 | Both products run the migrated Downloads surfaces. |
| 05–08 | [Product model](model/README.md) | 18–29 | Ownership, edits and inverse operations agree. |
| 09–13 | [Window and page runtime](runtime/README.md) | 22–36 | Page handoff, cancellation and shutdown have defined outcomes. |
| 14–18 | [Storage and migration](storage/README.md) | 23–38 | Conversion, recovery and final flush survive interruption. |
| 19–24 | [Presentation and sidebar](presentation/README.md) | 21–36 | Native hosts and rows use scoped projections. |
| 25–38 | [Feature migrations](features/README.md) | 59–106 | Remaining surfaces use their feature owners. |
| 39–41 | [Switch and retire](activation/README.md) | 12–20 | One writer is active and obsolete owners are removed. |
| 42–44 | [Optional engine optimizer](optimizer/README.md) | 20–35 | Discard recovery is verified before proactive policy. |
| 45 | [Optional domain modules](#45--optional-domain-modules) | To estimate | Keep one domain target or verify a smaller set of dependencies after extraction. |

**Core estimate — 164–282 engineer-days.** The optional optimizer adds
20–35. Brief 45 is outside both estimates. Calendar time depends
on review, parallel work and engine changes. Re-estimate after 04 using
actual effort, regressions and the cost of verifying both engines.

At `36c49aaf`, `ui/Sources/Ody` contained 233 Swift files and 46,202 lines.
85 files mentioned `WindowModel`, `SidebarStore` or `SidebarState`. The count
indicates how widely those names occur. Check each use before assigning it
to a replacement owner.

Briefs 01–44 are implemented. Briefs 42–44 added the engine optimizer with
its proactive policy disabled, as the [lifecycle
notes](../../features/page-lifecycle/README.md#the-decision-to-ship-it-disabled) explain. Brief 45 measured the domain's
consumers and [kept one domain target](../domain-modules/README.md). After brief 41 no file under `ui/Sources` or
`odk/Sources` mentions `WindowModel`, `SidebarStore` or `SidebarState`. The
[cleanup checklist](cleanup/README.md) has the evidence for each removal and
the compatibility code that was kept.

## Sequencing

1. Start with 01–04 in order. Review package membership, lifetime handling,
   rendering boundaries and teardown together before scaling the pattern.
2. Follow the prerequisites in each brief. After the pilot, work on the
   model and independent native primitives can overlap. Once the model
   supports edits, storage and runtime can progress in parallel.
3. Begin each feature once its actual dependencies are ready. Coordinate
   shared integration points such as window assembly and menu registration.
   Keep the owner of each mutable record and each event subscription clear.
4. Require the full rehearsal in 39 before enabling storage in 40. Separate
   cleanup in 41 so recovery paths remain reviewable. Optional engine work
   can start after 10. Enabling proactive policy waits for 41 and 43.

## Integration and verification

Keep main releasable. Use small reviewed pull requests into an integration
branch for changes that must ship together. Each change should build with
both engines. Update the [migration cleanup checklist](cleanup/README.md)
in the same PR that introduces or retires a temporary adapter. Record the
source location, replacement, removal brief and verification.
A read-only projection can bridge old and new models. Never allow both
models to write the same state or consume the same page stream.

- Follow the [platform conventions](../feature-folders/README.md). Preserve existing
  interactions unless a brief names a deliberate product change.
- Exercise each brief's scenarios with isolated data. Use the stub for
  repeatable failures and a renamed, isolated live bundle for engine behavior.
  Keep personal profiles and running browsers untouched. Record what was
  verified on each engine and any gaps.
- For migration rehearsals, use disposable fixtures, preserve original
  inputs and verify record counts, identities and recovery after interruption.
  Keep destructive actions disabled until their recovery path works.
- Before activation resolve any outstanding [quit](../lifecycle/README.md#quitting-safely)
  or [storage](../persistence/README.md) blockers. Validate the proposed rules
  for existing Favorites and ordinary tabs. Decide whether to support or
  disable whole-Space profile moves. Never reassign a Space in place.
- Refresh the affected feature notes as behavior lands. Remove legacy writers
  only after a successful switch. Retain supported import and recovery readers.

## 45 · Optional domain modules

**Phase 9 · After 41 · High reasoning** — This final phase can run even if
the team skips the optional engine optimizer. It never blocks activation.

Review the [domain model](../domain/README.md) once the legacy owners are gone.
Dia separates tab, content pane and Space models into distinct Swift modules.
Use those boundaries as candidates for Ody. For example, can a feature that
needs only Space identities avoid importing tab edits and archive records?

Map the consumers of `OdyDomain` and the types they use. Keep one target if
the same features need all the models. Otherwise extract one cohesive group
at a time and compare the dependency graph before and after each change.
Keep edits that enforce rules across models together. Preserve the existing
store owners, saved formats and [platform boundaries](../feature-folders/README.md).

**Verify** — Record the decision and the dependencies each extraction removes.
Check for cycles and new public API. If a split proceeds, build both products
and rehearse split edits, moving tabs between Spaces, undo and session restoration with
isolated data.

**Outcome** — One target. `OdyApplication`, `OdyPersistence` and `Ody` each
use every model, so no split removes a dependency from a target. The
[domain modules decision](../domain-modules/README.md) has the measured
graph, the splits considered and what would reopen the question. No split
proceeded. The one source change is the [import tidy](../domain-modules/README.md#import-tidy)
the measurement prompted, 47 unused import lines in 46 files. Both products
build in debug and release with it, and split edits, moves between Spaces,
undo and session restoration were rehearsed with isolated data on both
engines before and after, with the same recorded state.
