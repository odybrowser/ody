# Window and page runtime

> **Migration record.** These are the original briefs. See [Window and page runtime](../../../features/window-runtime/README.md) for the implementation.

Migrate one owner at a time. An active page must have one event consumer in either
runtime.

Use the [lifecycle contract](../../lifecycle/README.md) to trace
`BrowserWindowController.swift` and `WindowModel.swift` into
`odk/Sources/ODK/Page.swift` and `BrowserApplication.swift`. A window can close
during any asynchronous step.

## 09 · Window and context ownership

**5–8 engineer-days** · After 02, 06 · Extra high reasoning

**Scope** — ApplicationDelegate, BrowserWindowController, WindowModel

Introduce the coordinator and window-context owners. Leave native window creation
and restoration callbacks in the macOS shell. Bridge existing selection.

**Verify** — Open regular, private and auxiliary windows. Switch profiles in one
window without changing the other.

## 10 · Creation and events

**5–8 engineer-days** · After 07, 09 · Extra high reasoning

**Scope** — WindowModel page creation, observation and ODK integration

Key a single pending creation and event consumer by content. Revalidate generation,
context, page and holder. Forward immediate decisions synchronously.

**Verify** — Race two requests for the same Favorite. Switch Spaces before
completion and verify stale results cannot take focus.

## 11 · Handoff and holder lookup

**5–8 engineer-days** · After 10 · Extra high reasoning

**Scope** — Window coordinator, content holders, native page movement

Check engine acceptance before updating the holder. Keep each confirmed move and
reconcile missing split panes with placeholders.

**Verify** — Transfer a shared split, exercise refusal with a controllable stub, and
verify history and requests follow actual holders live.

## 12 · Window close and cancelled unload

**4–7 engineer-days** · After 08, 11 · Extra high reasoning

**Scope** — Window close delegates, closing groups, browser cleanup

Exclude closing receivers immediately. Record recoverable window membership on
approval. Ensure every pending operation reaches a terminal state.

**Verify** — Close two windows concurrently. Cancel a leave prompt and confirm no
orphan or duplicate page.

## 13 · Quit coordination

**3–5 engineer-days** · After 12 · Extra high reasoning

**Scope** — Application termination, pending requests, ODK quit contract

Serialize quit attempts. Flush before leave checks and reserve a final flush before
engine shutdown. Prove that a failed final flush can be retried or safely cancelled
after approval. If needed, extend ODK and both adapters before activation.

**Verify** — Reject quit on a running download or leave prompt. Confirm retry works
and session services remain live after cancellation.

Return to the [migration plan](../README.md).
