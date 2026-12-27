# Start contributing to Ody

Ody has a native Mac interface written in Swift and a browser engine built on
Chromium. You can build the whole interface before downloading Chromium.
Start with the smallest build that exercises the change you want to make.

**[Explore the architecture](../architecture/README.md)** ·
[Product vocabulary](../decisions/vocabulary/README.md) ·
[Who owns what?](../decisions/application/README.md#where-decisions-live)

A tab holds one or more destinations. Pin it and every standard window on
that Space can see it. Leave it ordinary and only its own window lists it.
Both builds use the same stores and native UI.

## Get a development build

Use an Apple silicon Mac with Xcode 27 or newer in `/Applications/Xcode.app`.
Open Xcode once to finish setup. Clone the repository and create a branch.
If you already have a checkout, start from its root.

```sh
git clone https://github.com/odybrowser/ody.git
cd ody
git switch -c my-first-change
scripts/run.sh --stub
```

You should see a native Ody window. The sidebar, menus and settings are real.
Pages are placeholders supplied by `ODKStub`. Quit this development copy
before rerunning the script. The build replaces its app bundle.

**Working on engine behavior?** The live build needs a Chromium checkout.
Run `scripts/build.sh --check` to check prerequisites without downloading
Chromium. See the [build instructions][build] for disk space, the initial
build and how to use an isolated data directory.

## Decide where your change belongs

| If the change concerns… | Begin with… |
| --- | --- |
| Layout, input or a window’s selection | [UI architecture](../architecture/ui/README.mdx) |
| An edit to saved records | [State and mutations](../programming/state/README.mdx) |
| Restoring windows, sessions or backups | [Persistence and recovery](../programming/persistence/README.md) |
| A Swift command, event or request from the engine | [ODK](../architecture/odk/README.mdx) and its [protocols](../reference/README.md) |
| Native objects, delegates or ownership in Chromium | [Core](../architecture/core/README.mdx) |
| Behavior inside Chromium itself | [The Chromium boundary](../architecture/chromium/README.md) |

A useful first question is *who owns the value I want to change?* A window
owns its selection. The shared store owns a tab’s custom name. The engine
owns the document currently displayed in a page. All three can affect the
same row on screen.

## Read the code in order

1. **[Architecture](../architecture/README.md)** — follow startup from the
   executable into the app. Locate each module in the repository.
2. **[Primitives](../primitives/README.md)** — distinguish a profile from a
   context, a tab from a page, and selection from ownership.
3. **[Programming model](../programming/state/README.mdx)** — trace an edit
   through the store, then follow events and persistence.
4. **[Your first change](../guides/first-change/README.md)** — add a small
   command, rebuild it and check its behavior in two windows.

Already know the model? Jump to the [development guides](../guides/README.md)
or [search the Swift declarations](../reference/members/README.mdx).

## Before you open a pull request

Keep the change focused. Describe the behavior before and after, which
layers changed, which builds you exercised and any remaining gaps.
[Verification and pull requests](../guides/verification/README.md) covers
the commands and review checklist.

[build]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#build-and-run
