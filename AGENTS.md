# Notes for agents

Read [CONTRIBUTING.md](CONTRIBUTING.md) first. These are the working rules the
author has asked for, in addition to it.

## Comments

Write a comment only when it says something the code can't: a decision and
its reason (often "as Arc does"), ownership or lifetime that isn't visible at
the call site, or a workaround for something in Chromium. Never restate what a
method does or what a type is for; the name does that. Doc comments on ODK's
public protocols are the exception, kept to one or two lines. When in doubt,
leave the comment out.

## Code

Thin vertical slices across UI, ODK, Core and Chromium, with seams in their
final shape even when the slice is small. Concise code, no unit tests for now.
Only the shortcuts the slice names; matching Arc's hotkeys is its own PR.
Product behavior follows what research in `docs/.local/research/` confirmed
about Arc; label a decision as Ody's own where Arc's behavior is unknown.

## Commits

Conventional lowercase subjects, no body: `feat(ui):`, `feat(odk):`,
`feat(core):`, `fix:`, `docs:`, `chore:`. No attribution trailers or footers
in commits or pull requests.

## Workflow

Present the plan and wait for an explicit yes before writing code. Format with
`swift format --in-place --recursive ui odk` and clang-format from
`.local/chromium/depot_tools` before committing. Verify on the stub and on the
live engine with a renamed copy of the bundle, never by driving the author's
own running Ody.

## Fable implementation threads

Include these steps when assigning an approved implementation phase to Fable.
Research and review-only threads do not open PRs.

For application migration work, update the [cleanup checklist](docs/decisions/migration/cleanup/README.md)
when introducing or retiring temporary code. Name its replacement, removal
brief and how to verify the change.

1. After verification, push the phase branch and open one pull request for
   review without waiting for a separate prompt. Return the link to the
   orchestrator. Leave merging to the author.
2. Read the checks, PR conversation, reviews and inline threads. Keep a PR
   watch active for late feedback from Greptile, Codex and other reviewers.
   Passing checks or an initially empty review queue can precede comments.
   Use one watch per PR. If the implementation agent cannot watch, the
   orchestrator watches and routes new feedback to the same thread.
3. Verify findings against the current code. Fix valid issues in scope,
   rerun affected checks, push to the same PR and check again for feedback.
   Report what changed, verification gaps, unresolved concerns and reasons
   for declining any suggestion. Flag scope changes for the author.
4. Before resolving a review conversation, reply in that thread with what
   changed, why it addresses the finding and how it was verified. Link the
   fix commit when useful and name any verification gap. Leave open issues
   unresolved.
