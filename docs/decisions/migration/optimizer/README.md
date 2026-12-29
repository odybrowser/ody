# Optional engine optimizer

> **Migration record.** These are the original briefs. Proactive optimization is now the Memory Saver setting, on by default. See [Page lifecycle](../../../features/page-lifecycle/README.md) for the implementation.

Separate from the core estimate. The browser remains usable while this work is
deferred.

Start at `odk/Sources/ODK/Page.swift` and `core/browser/page_impl.mm`. Follow the
[resource policy](../../lifecycle/README.md#resource-policy). The stub can exercise
refusal and retry. Actual discard and memory effects require the live engine.

Briefs 42–44 are implemented. The [lifecycle
notes](../../../features/page-lifecycle/README.md) record what was built, the
measurements and what stayed unverified. The proactive policy of brief 44
shipped disabled and is on by default since 2026-12-28.

## 42 · Discard recovery

**6–10 engineer-days** · After 10 · Extra high reasoning

**Scope** — ODK, Core and live and stub page adapters

Expose actual page lifecycle state. Verify and repair reload-on-activation behavior
before enabling proactive policy.

**Verify** — Force an isolated background discard. Reactivate in the original window
and repeat after a handoff, checking history, navigation and focus.

## 43 · Freeze and discard operations

**7–13 engineer-days** · After 42 · Extra high reasoning

**Scope** — ODK lifecycle requests and Chromium eligibility

Add explicit outcomes and releasable freeze votes. Let the engine refuse requests.
Keep proactive policy disabled.

**Verify** — Exercise refusal and verify playback, capture, forms and visible panes
remain protected.

## 44 · Background resource policy

**7–12 engineer-days** · After 43, 41 · Extra high reasoning

**Scope** — Application optimizer and engine pressure policy

Add conservative idle policy and compare memory and activation behavior. Enable only
after recovery and eligibility are verified.

**Verify** — Measure baseline versus candidate on the same browsing workload. Check
no loss of navigation or protected content.

Return to the [migration plan](../README.md).
