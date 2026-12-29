# Page and window lifecycle

This design record explains the original responsibilities and constraints.
See [window and page runtime](../../features/window-runtime/README.md) for the implementation.

A saved destination survives without a page. Track the runtime operation,
the engine's state and the [pane presentation](../presentation/README.md)
independently. A background page can still be loading. A selected pane can
show a placeholder. A crashed renderer need not end the page's identity.

## Creation and events

The coordinator indexes active content by context and content ID. Each
entry names one holder and generation. Window context controllers retain
the actual resources. Update the index and owner together on the main actor.
Never infer ownership by scanning selected rows.

| Phase | Accepted result |
| --- | --- |
| Absent | Reserve a generation before requesting a page. Join concurrent requests for the same content. |
| Creating | Bind a matching page once. On failure record a retryable result. Release an obsolete result through its original adapter. |
| Live | Route events by the reporting page. Resolve the current tab using the content index. |
| Transferring | Serialize competing moves and close requests. Keep the current holder until the engine answers. |
| Releasing | End page-bound work and relinquish the page. Preserve the logical content. |
| Closing | Wait for the engine to confirm or cancel. Keep the event consumer alive. |
| Failed or terminated | Clear the reservation for this generation only. A retry gets a new generation. |

Before any suspension, record which operation is pending. On return, check
context, content, generation and page identity. If the window changed, route
a valid result to its current eligible holder through the handoff protocol
or release it. A background result can remain live without attaching or
taking focus. A removed destination cannot be recreated by a late event.

Each page has one event consumer. Keep the subscription through a handoff.
Resolve the current presenter for permission prompts and dialogs. Transfer or
dismiss the presentation without duplicating the reply. When ODK invalidates
a request, dismiss it without replying again.

## Handoff

1. Confirm both windows use the same context, the source still holds the
   page and the receiver is open and accepting content.
2. Prepare the receiving browser and reserve the move. Call
   `Page.move(toWindow:)`. On refusal clear the reservation and retain the
   original page, routing and attachment.
3. On success relocate the page, update the index and redirect requests.
   Reconcile both hosts. A shared tab can stay selected in both windows.

Move each split destination and any associated Peek separately. Preserve
each confirmed result. If one page refuses, keep it at its actual holder
and show a placeholder where needed. Keep a Peek tied to its source and
dismiss any presentation that can no longer be anchored. Report incomplete
movement. Recover by retrying only outstanding pages. An ordinary tab's list
edit has one result even when page movements finish separately. A cross-profile
move uses [recreation](../persistence/README.md#cross-profile-moves).

## Closing and releasing

| Intent | Outcome |
| --- | --- |
| Close an ordinary tab | Ask each live page to close. Archive the tab as one group after approval. An unloaded tab can be archived immediately. |
| Close a pin | Keep the row. Hand off content needed elsewhere or unload at the actual holder. |
| Close a Favorite | Deselect it locally. Keep the tile and reset a locally held navigated page to its saved address when appropriate. Do not reset another window's active page. |
| Remove a Favorite | Explicitly remove and archive after the applicable close checks. |
| Close one pane | Remove the destination on approval. Apply tab policy for the final pane. |
| Hide a surface | End the presentation only. Resolve any separate close intent explicitly. |

`Page.close()` starts a request. Only `closed` confirms it. On
`closeCancelled` retain the logical group and restore a usable selection.
Already closed members can reload from retained content. Keep any available
reopen handles. Never claim a cancelled group as an Archive entry. Resolve
pending creations, self-closing pages and repeated callbacks once.

## Closing a window

Mark the window as closing before looking for receivers. Hand off eligible
shared pages, then call `askToLeave(windowIDs:)` for what remains. Other
closing windows cannot receive content. Approval counts only for the pages
that were asked: a page the engine opened in the window since is asked before
the window closes. On denial restore eligibility and reconcile presentations.
Completed handoffs stand. On approval retain the regular window's recoverable
lists and selection, end outstanding work, close the engine window once and
unregister its controllers. Private windows leave no recovery records. A
forced close must still clean up the registry.

## Quitting safely

Serialize quit attempts. Resolve download and update decisions first. Pause
new conflicting work and flush pending product edits. Ask the engine to run
leave checks. A refusal resumes the app. After approval, capture final links
and flush while pages still exist. Approval counts only for the pages that
were asked: a page that arrived since, in an asked window or a new one, gets
its own leave check before anything shuts down. Only then call
`saveSessionsForQuit()` once and `terminate()`. Core shuts down session
services during the save in `core/app/engine.mm`.

**Recovery after leave approval.** A final write can fail after leave approval. Retry while
holding approval. To return to browsing instead, call
`cancelLeave(windowIDs:)`, the reset ODK, the live adapter, the stub and Core
gained with brief 13, and let the next quit run fresh checks. Do not continue
past a failed save or assume cancellation is safe. The [runtime
notes](../../features/window-runtime/README.md#quitting) record what was built.
Core was rebuilt in full with that change through `scripts/build.sh` and the
live checks were repeated on that build: a final write that fails after
approval, Keep Browsing, browsing on, a fresh leave check and a quit that
commits. The bundle scripts stop on an engine that lacks the method.

## Resource policy

Releasing an Ody page destroys that runtime association. Chromium can freeze
or discard a renderer under a different contract: the page, its holder, its
consumer and its history stay.

| Event | What ends | What stays |
| --- | --- | --- |
| Freeze | The page's tasks, until it is shown or something blocks | The renderer and everything in it |
| Discard | The renderer and what only it held: form values, scroll position, script state | The Ody page, its identity, holder, consumer and history. The tab gets a new engine session ID |
| Release | The Ody page | The saved tab and its session link |
| Crash | The renderer, unasked | The page, in its crashed state until the user reloads |
| Close | The page and, for an ordinary tab, its row | An Archive entry |
| Auto-archive | A tab's row once it is old enough | An Archive entry. It is unrelated to memory |

Ody supplies user intent: how long a page has gone unwanted, and that a page
presented in any window, moving, closing or being asked to leave is never
touched. The engine decides whether a request is safe and reports the actual
outcome: done, refused with what protects the page, unknown or failed. Unknown
eligibility means skip. Activation and showing a page load a discarded one
again. Memory pressure stays Chromium's own and uses the same recovery.

The idle policy never closes or archives a tab. It shipped disabled at
first: [discard recovery](../migration/optimizer/README.md) and the
protections were verified on the live engine, but typed form input, a
request still in flight and focus after recovery were not. Since 2026-12-28
it is the Memory Saver setting,
[on by default](../../features/page-lifecycle/README.md#on-by-default). The
[lifecycle notes](../../features/page-lifecycle/README.md) record what was
built, measured and left open.
