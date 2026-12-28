# Notes for agents

Read [CONTRIBUTING.md](CONTRIBUTING.md) first. These are the working rules the
author has asked for, in addition to it.

## Comments

Write no comments in source files. Put a decision and its reason, often "as
Arc does", in the feature's note under `docs/features/`, in its "Decisions
that moved with their members" section, or in a decision record. Keep only
what a tool or a licence needs: a directive such as `// swift-tools-version`
or `// swift-format-ignore`, and a legal notice. When you refactor a file,
remove the comments it has and carry what they say into the note.

## Code

Thin vertical slices across UI, ODK, Core and Chromium, with seams in their
final shape even when the slice is small. Concise code, no unit tests for now.
Only the shortcuts the slice names; matching Arc's hotkeys is its own PR.
Product behavior follows what research in `docs/.local/research/` confirmed
about Arc; label a decision as Ody's own where Arc's behavior is unknown.

UI code lives in a feature folder under `ui/Sources/Ody/Features/`. Portable
decisions, commands, state and rules go in the feature's own folder, which
builds into `OdyApplication` or, for a feature listed in `featureModules`,
into its own target. Mac views, controllers and platform-bound adapters go
in its `macOS/` child, which builds into `Ody`. Split a mixed file and keep
only the narrow native binding on the Mac side. List a new portable file in
`sharedFeatureSources` in `ui/Package.swift`. Import each module a file
names, and re-export none. A feature target depends on `OdyIdentity` at
most. A feature that needs the domain or another feature stays in
`OdyApplication`. The [feature folders](docs/decisions/feature-folders/README.md)
decision has the rules, when a feature gets a target and what still stays
native.

Give a file one responsibility. Aim for 50–150 lines, review cohesion near
250 and split by responsibility above 300. Do not split shared mutable state
across extensions to get under a number.

## Commits

Conventional lowercase subjects, no body: `feat(ui):`, `feat(odk):`,
`feat(core):`, `fix:`, `docs:`, `chore:`. No attribution trailers or footers
in commits or pull requests.

## Workflow

Present the plan and wait for an explicit yes before writing code. Format with
`swift format --in-place --recursive ui odk` and clang-format from
`.local/chromium/depot_tools` before committing. Run
`scripts/check_architecture.py` after adding, moving or renaming a Swift
file or editing an import or a manifest. Its
[rules](docs/architecture/checks/README.md) say what it checks and what
still needs a reader. Verify on the stub and on the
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
