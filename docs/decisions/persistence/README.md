# Persistence and recovery

This is the proposed storage design. The [saved state guide](../../features/saved-state/README.md)
describes today's files and the [storage note](../../features/storage/README.md)
what is built so far. Keep the existing writer authoritative until the
[activation rehearsal](../migration/activation/README.md) succeeds.

## What survives

| Authority | Durable data |
| --- | --- |
| Application database | Ordered Space references, window IDs and kinds, last Space, selection, focus by content and recoverable closed windows |
| One database per regular browser context | Spaces, roots, folders, membership, tabs, contents, Archive, session associations and transfer records |
| Chromium | Navigation history, restorable pages and profile services |
| Native shell | Window frames and platform preferences |

Use versioned SQLite schemas through GRDB. Store embedded contents as ordered
rows under their tab. Load a tab as a complete value and derive reverse
indexes. Keep the profile identity from the engine. Validate references
across databases since one database cannot enforce all relationships.
Exclude incognito records, selections, sessions and previews from persistent
stores and backups. Keep transient overlays, pending prompts, live pages and
current-run closed-page handles in memory.

## Writing and recovery

1. Check schema compatibility, context identity and integrity before allowing
   writes. Keep an unreadable or newer store intact. Never save an empty
   fallback over it.
2. Queue typed mutations in revision order on one serial writer per database.
   Commit a complete logical edit in a transaction. Advance the durable
   revision only on success. Acknowledge exactly the revisions committed.
3. Coalesce replaceable values such as geometry. Start by measuring a 500 ms
   delay and a two-second maximum wait. Preserve ordering across membership
   edits, moves and explicit flushes.
4. Keep failed writes pending, report the failure and retry in order.
   Apply backpressure if the queue cannot drain. Require a successful flush
   before backup, format activation and [quit](../lifecycle/README.md#quitting-safely).

For Restore Data, pause mutations, settle pending transfers and flush all
participating writers. Capture consistent SQLite backups and referenced
assets under one generation manifest. Verify the complete set before rotating
older backups. Restore into a new directory, validate it, keep a pre-restore
copy and atomically select the replacement generation. Never mix contexts
from different snapshots or assume Chromium can restore an old navigation.

## Cross-profile moves

A move recreates a tab with new IDs. Two databases can commit at different
times. Use a unique move ID, a single durable decision at the source and
idempotent retries. Neither half may independently decide to publish.

| Step | Work | If interrupted |
| --- | --- | --- |
| Prepare | Confirm the move, reserve both endpoints and check current ownership, revision, destination and profile availability. Obtain required page close approvals. | The original remains authoritative. Recover any closed pages on demand. |
| Stage | Write a hidden destination with new tab and content IDs, preserving order and permitted metadata. Exclude cookies, credentials, session links and live handles. | Discard the stage only after establishing that the source never committed. |
| Decide | Recheck the reservation. Retire the source and record the move decision with a recovery copy in one source transaction. | The move is committed. Finish publication even if the original window is gone. |
| Publish | Reveal the destination once using the move ID and acknowledge it durably. | Retry publication or acknowledgment without creating another tab. |
| Finish | Verify the destination, retire temporary recovery data and release reservations. | Repeated cleanup is safe. |

A denial or cancellation before the decision leaves every source destination
available. After the decision, show pending completion until publication
succeeds. If a database is unavailable, preserve the evidence and defer
conflicting changes. Block deletion of participating profiles and Spaces
while unresolved. Reconcile transfers before showing affected records on
startup. Never journal private data. Whole-Space migration remains undecided.

## Startup and session matching

1. Load regular data and resolve contexts against the engine. Account for a
   stub that cannot enumerate every profile. Quarantine unresolved records
   instead of attaching them to the default profile.
2. Rebuild indexes, recover moves and validate window references. Configure
   session restoration before opening the first window. Restore eligible
   window IDs, attach native windows and register each expected browser.
3. Call `finishedRestoringWindows()` after the eligible hosts have registered.
   This marks the end of window registration. A browser's `restoredPages`
   batch may still arrive asynchronously.
4. Match a returned page's last session ID in its context and window to one
   saved content ID. Claim each page and content once. Reject duplicates,
   wrong contexts, removed contents and obsolete generations. Store the fresh
   association after binding. A newer user selection wins.
5. An empty batch resolves a wait. A missing batch remains unresolved.
   Protect unresolved links from early writes. On explicit fallback, retire
   the pending claim before loading the saved address. Dispose of late pages
   safely. A split can recover one destination from history and load another
   on demand.

Reopening a closed regular window consumes its record once. Restore ordinary
lists under the original window identity where available. Validate each
remembered selection against current membership. Use an engine browser
session when supported. The Archive remains available independently.

## Proposed legacy conversion

Run a versioned import against a copy. Keep a stable ID map for retries.
Validate these policies on disposable fixtures before adopting them.

- **Profile Favorites** become an ordered list in each existing Space of that
  profile. Keep one canonical identity and session association. Other copies
  get fresh tab and content IDs. Preserve unplaceable records for recovery.
- **Shared ordinary lists** need one primary window per tab. Prefer a valid
  holder or session match, then saved selection, recency and a stable ID
  tie-break. Use a recoverable window if none exists. Give other windows
  selecting that tab independent copies without shared session links.
- **Splits** retain the group ID as the tab ID. Map children to ordered
  contents. Carry layout, saved addresses, pane proportions and valid session
  links. Translate focus and references through the same map.
- **Folders and history** preserve parentage, sibling order, managed-folder
  rules, custom metadata and recoverable Archive entries. Report invalid
  paths, missing profiles, assets and unmatched references explicitly.

Reconcile source counts against retained, copied and unresolved records.
A repeated conversion must yield the same mapping. Keep the original files
untouched. Once new edits exist, reverting to an old snapshot would lose
them. Require a forward recovery or an explicit restore with that loss
explained.
