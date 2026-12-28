# Domain modules

**Design decision · Brief 45.** `OdyDomain` stays one SwiftPM target. Dia
keeps its tab, content pane and Space models in separate Swift modules, and
[brief 45](../migration/README.md#45--optional-domain-modules) asked whether
the same boundaries would let Ody's code depend on less. They would not.
Every target that uses the [tab domain](../domain/README.md) uses all of it.
A split would add modules and edges while each target still reached every
model.

The decision changed no saved format, package manifest or behavior. The one
source change is the [import tidy](#import-tidy): 47 import lines that named
a module their file did not use.

**Phase 14** took the step that
[would change the decision](#what-would-change-the-decision). Ten feature
folders build as targets of their own, and the identifiers moved under them
into `OdyIdentity`. The values, the records with their Archive and transfer
records, the invariants and `TabEdit` are still one target, for the reason
[given below](#inside-the-module). The sections from here to
[Left as it is](#left-as-it-is) are the measurements of brief 45 as they
were written. [Phase 14](#phase-14--identities-and-feature-targets), at the
end, has what changed.

## Who uses the domain

Measured at `f641dffd`, after the [migration](../migration/README.md)
removed the legacy owners.

| Target | Declares | Reaches |
| --- | --- | --- |
| `OdyDomain` | OrderedCollections, IdentifiedCollections | Both packages |
| `OdyApplication` | `OdyDomain` | `OdyDomain` and both packages |
| `OdyPersistence` | `OdyApplication`, `OdyDomain`, GRDB | The same and GRDB |
| `Ody` | `OdyApplication`, `OdyDomain`, `OdyPersistence`, ODK, DomainParser, Sparkle | Everything above and its own three packages |
| `OdyLive`, `OdyStub` | `Ody` and one engine | Everything `Ody` reaches |

Three targets depend on `OdyDomain` directly. The graph has no cycle and no
module re-exports another. Everything the domain shares is `package`, and
nothing is `public`. The two executables reference no domain symbol.

## What each target uses

The domain's 37 files fall into nine groups. Each count is the number of a
target's files that reference a symbol of the group.

| Group | Types | `OdyApplication` | `OdyPersistence` | `Ody` |
| --- | --- | --- | --- | --- |
| Identity | `Identifier` and the typed IDs, `ContextID`, the session IDs | 121 | 11 | 151 |
| Themes | `ThemeColor`, `WindowTheme` | 11 | 1 | 55 |
| Space | `Space` | 12 | 3 | 22 |
| Content | `Content`, `MuteSetting`, `SessionLink` | 12 | 2 | 31 |
| Tab | `Tab`, `TabLayout` | 27 | 2 | 53 |
| Outline | `Folder`, `ItemID`, `ContainerKey`, `ParentID`, `ItemPlace` | 30 | 4 | 51 |
| Archive | `ArchiveRecord`, `ClosedTab`, `ClosedContent` | 8 | 2 | 11 |
| Records | `ContextRecords`, `RecordChanges`, `TransferRecord`, `InvariantViolation` | 25 | 6 | 34 |
| Edits | `TabEdit`, `Expectation`, `EditRejection` | 24 | None | 31 |
| Any | | 131 of 239 | 12 of 23 | 195 of 503 |

`OdyApplication` and `Ody` use all nine groups. `OdyPersistence` names no
edit. It still reaches `TabEdit` through `OdyApplication`, whose storage
interfaces it implements. So no candidate module could be left out of a
target's dependencies.

## Files and features that use less

A file is a smaller unit than a target, and many files use little. 338 of
the 765 files in the three targets reference the domain.

| Uses only | By the file's own references | Following the files it references |
| --- | --- | --- |
| Identities | 129 | 82 |
| Identities or theme values | 187 | 125 |
| Values, with no Archive record, context record or edit | 256 | 157 |

Brief 45 asks whether a feature that needs only Space identities can avoid
tab edits and Archive records. 102 files name `SpaceID`. 67 of them
reference no Archive record, context record or edit. 30 still reference
none once the files they use are followed.

Eight portable feature folders stay inside identities even then: Capture,
Dialogs, LittleOdy, Media, Peek, Profiles, SidebarPreviews and Switcher.
Themes and Toasts stay inside theme values. In the native target Themes,
Toasts, ToolTips, Updates and WindowContents use theme values alone. Every
other native feature folder reaches the context records and their edits
through the files it uses. `WindowContents/` held the status text views,
which Phase 11 moved to `Features/Presentation/macOS/`.

These files are compiled into `OdyApplication` and `Ody`. Both targets also
hold the stores and the features that edit them. Each keeps every domain
dependency whatever its files import.

What code uses alone is identities and theme values. The three models are
read together with the records: 31 of the 37 files that reference `Space`
also reference an Archive record, a context record or an edit. So do 30 of
the 45 that reference `Content`. 20 of the 21 that reference an Archive
record also reference a context record or an edit.

## Inside the module

| Group | References |
| --- | --- |
| Identity, themes | Nothing else in the module |
| Space | Identity, themes |
| Content, outline | Identity |
| Tab | Identity, content |
| Archive | Identity, content, tab, outline, records |
| Records | Identity, Space, content, tab, outline, Archive |
| Edits | Every other group |

Archive and records reference each other. `ContextRecords` holds the
Archive, and `closedTab(_:)` and `closedContent(_:detachedAs:)` read the
records to describe what a close keeps.

Edits write the nine collections of `ContextRecords`. Their setters are
internal to the module, so `apply(_:)` is the only way another target can
change a context's records. With records and edits in separate modules
those setters would become `package`. Any target could then assign `tabs`
or `membership` without a check.

## Splits considered

| Split | Domain modules | Edges from the three targets | Target that reaches less |
| --- | --- | --- | --- |
| One target | 1 | 3 | |
| Identities apart | 2 | 6 | None |
| Identities and theme values apart | 3 | 9 | None |
| Space, content and tab modules as in Dia, with records and edits over them | 6 | 18 | None |
| Records and edits apart | 2 | 5 | None |

Identities and theme values could move without a change of access, because
they reference nothing else. 129 files would import the identity module in
place of `OdyDomain` and 154 would import both. With Dia's boundaries 84 of
the 338 files would import three to five domain modules.

A narrower import would only limit the names a file can write. Swift
resolves a member without the file importing its module. Seven files use
`WindowTheme`, `TabLayout` or an identifier through a property and have no
`import OdyDomain`.

With records and edits apart `OdyPersistence` would not declare the edits
module and would still reach it through `OdyApplication`. The two stay
together whatever the targets need, for the setters above.

Build time gives no reason to split. On an 18-core M5 Pro a clean debug
build of `OdyStub`, packages included, took 51 seconds. A rebuild after
adding a `package` member to `TabEdit` took 9 seconds.

## What would change the decision

Feature targets would. If a feature folder became its own target, the ten
portable folders above could depend on an identity or theme module alone.
Extract identities first in that case: 283 of the 338 files reference them
and they reference nothing. Keep `ContextRecords`, its Archive and transfer
records, the invariants and `TabEdit` in one module in any layout.

## How it was measured

Build `OdyStub` and `OdyLive` in debug with the command in
`scripts/lib/bundle.sh`. The compiler writes an index of every symbol
occurrence under `.build/swift/out`. Read it with the toolchain's
`libIndexStore` and keep the occurrences of symbols that belong to
`OdyDomain`. A file reaches another when it references a symbol the other
defines. The target edges are from `swift package describe --type json`.

A search by name would miss a member used through a property and would count
other modules' names, such as SwiftUI's `Tab`. `ui/Sources` has no
conditional compilation, so a release build references the same symbols.

Following references works by file: a file that uses one member of another
counts as reaching everything the other references. The second column of
the file table is therefore a lower bound. Dia's module layout is taken from
the brief and was not inspected again.

## Import tidy

The measurement found imports that name a module the file does not use.
They were removed with this record.

- 31 files imported `OdyDomain` and referenced nothing in it.
- 16 files of `OdyApplication` imported `OdyApplication`, which the compiler
  ignored with a warning on every build.

`SpaceCommands.swift` was in both lists, so 46 files lost 47 lines. No
target's dependencies change and `ui/Package.swift` is as it was.

| Check | Result |
| --- | --- |
| Builds | `OdyStub` and `OdyLive` build in debug and release. A clean debug build of `OdyStub` reports 2 warnings where it reported 18: the 16 self-import warnings are gone and none is new. |
| Index | Every file defines and references the same symbols of the four targets, the same number of times. Only the line of a definition moved, in the 46 files. No file imports `OdyDomain` without using it and none imports its own module. |
| Executables | Clean builds of the sources before and after, at one path, have the same symbols. In release the sections keep their sizes and 167 instructions differ, each a constant 1 or 3 lower, as many as the lines removed above it in its file: a source line handed to a runtime check. In debug five closures of three edited files are one instruction longer or shorter, and the one inspected loads that line another way. The sources before, built twice, give the same bytes. |
| Rehearsal | Debug builds of both products, before and after, ran the same 27 steps on isolated copies with the stub and with Chromium: five pages, a second Space, a split of three, its orientation and proportions, a pane separated, a tab and a split moved to the other Space and back by Undo, a close undone, then a quit and a relaunch. The state recorded after each step and after the relaunch is the same before and after, three runs each. |
| Release | Each release executable, before and after, launched on a new directory and on the directory a rehearsal saved, twice. It stayed up, reported no storage error and left the saved rows as they were. |

Limits of the check: the steps were driven by a debug-only probe that calls
the window's owners, compiled into the scratch builds and never committed.
No pointer or key reached the copies, and no edit was driven in a release
build. Whether the launch page was live at a step, and whether a session was
already linked, varied between runs of one build and were left out of the
comparison. The index covers the four targets' own symbols, not SwiftUI's or
AppKit's. Chromium was the development build, not the official one.

## Left as it is

None of these changes what a target depends on. Each belongs to a change
that edits the files for another reason.

- Seven files use `WindowTheme`, `TabLayout` or an identifier through a
  property without importing `OdyDomain`. The compiler warns about one,
  `StatusTextView.swift`.
- `ContextReader`, `TransferPlan`, `ImportTranslation` and
  `LegacyTabConverter` import IdentifiedCollections to build a tab's
  contents. Their targets receive that package through `OdyDomain` and do
  not declare it. `--explicit-target-dependency-import-check` reports
  nothing under the default build system, so the manifest was compared with
  the imports by hand. Phase 12 declared the package in `OdyApplication`,
  `OdyPersistence` and `Ody`, and the
  [architecture check](../../architecture/checks/README.md#imports) now
  refuses an import its target does not declare.
- 91 of the domain's 462 `package` declarations are referenced only inside
  it. Most are rejection and violation cases and record fields. Five are
  helper methods: `keepsAddress(_:)`, `subtreeDepth(of:)`,
  `position(among:)`, `settleLayout()` and `pendingTransfers(naming:)`.

## Phase 14 · Identities and feature targets

Phase 14 took the step that
[What would change the decision](#what-would-change-the-decision) names,
measured again at `de3c3ca2`. It changed no declaration, access, saved
format or behavior. A file's target and its import lines are all that
differ.

### What moved

| Target | Files | Source | Depends on |
| --- | --- | --- | --- |
| `OdyIdentity` | 4 | `Sources/OdyIdentity/`, the four files that were `OdyDomain/Identity/` | Nothing |
| `OdyDomain` | 33 | `Sources/OdyDomain/` | `OdyIdentity` and both packages |
| Ten feature targets | 43 | A feature folder each, without its `macOS/` child | `OdyIdentity` for seven, nothing for three |
| `OdyApplication` | 250 | The other shared feature files | `OdyDomain`, `OdyIdentity`, `OdyCapture`, `OdyLinkRouting`, `OdyProfiles`, `OdyUpdates` |
| `OdyPersistence` | 23 | `Sources/OdyPersistence/` | `OdyApplication`, `OdyDomain`, `OdyIdentity`, GRDB |
| `Ody` | 502 | The 35 `macOS/` folders | Every target above, ODK, DomainParser, Sparkle |

The [feature folders](../feature-folders/README.md#feature-targets) decision
lists the ten with what each holds and how to add one.

`Identifier`, the typed IDs, `ContextID` and the session IDs keep their
names, their `package` access and their coding. A saved identifier is the
same bare UUID string, as a value and as a dictionary key.

372 files changed by import lines alone, and no other line of them. 316
gained `import OdyIdentity`: 134 in place of `import OdyDomain`, close to
the 129 the earlier count expected, and 182 beside their other imports. 92
gained the import of a feature module, and 41 of those dropped
`import OdyApplication` for it. A file imports a module when it writes one
of the module's top-level names, or uses one of its members and imported
the module the member came from. An import went only where every name the
file took from that module had moved.

### Which features

A feature folder became a target when its shared files referenced no other
feature folder, used the identifiers at most from the domain, and held a
state machine or a set of rules rather than a helper or two. The index gave
each feature's references at `de3c3ca2`.

| Feature | Shared files | Lines | From the domain | Other features it references | Decision |
| --- | --- | --- | --- | --- | --- |
| Media | 5 | 203 | `PageID` | None | `OdyMedia` |
| Switcher | 2 | 104 | `ContentID` | None | `OdySwitcher` |
| Capture | 4 | 57 | `PageID` | None | `OdyCapture` |
| Profiles | 5 | 128 | `ProfileID` | None | `OdyProfiles` |
| Dialogs | 2 | 70 | `PageID` | None | `OdyDialogs` |
| SidebarPreviews | 4 | 129 | `ProfileID`, `TabID` | None | `OdySidebarPreviews` |
| LinkRouting | 7 | 296 | `PageID` | None | `OdyLinkRouting` |
| AdBlocker | 3 | 230 | Nothing | None | `OdyAdBlocker` |
| LiveFolders | 4 | 255 | Nothing | None | `OdyLiveFolders` |
| Updates | 7 | 353 | Nothing | None | `OdyUpdates` |
| Peek | 6 | 204 | Identifiers | Commands | Stays |
| LittleOdy | 10 | 381 | Identifiers | Commands | Stays |
| Navigation | 11 | 481 | Identifiers | Commands, Presentation | Stays |
| Developer | 3 | 117 | Nothing | Commands | Stays |
| Themes | 5 | 361 | Theme values | None | Stays |
| Toasts | 2 | 128 | Theme values | None | Stays |
| Application | 4 | 176 | Nothing | None | Stays |
| Settings | 2 | 24 | Nothing | None | Stays |
| Extensions | 2 | 26 | Nothing | None | Stays |

Peek, LittleOdy, Navigation and Developer each define a command enum that
`WindowCommand` in Commands gathers, and each takes `CommandHandling` or
`CommandState` back from Commands. A target for one of them would need
Commands, which needs it. Breaking that would take a protocol added only to
allow the split. [Files and features that use less](#files-and-features-that-use-less)
counts Peek and LittleOdy among the folders that stay inside identities.
That count followed the domain alone, not what a feature takes from another
feature.

Application holds `ControllerLifetime`, `ChangeFlag` and the quit sequence,
which the controllers of `OdyApplication` stand on. Downloads and Archive
use it, so it is the application target's own base and not a feature
beside it. Settings and Extensions are two short files each.

**Theme values.** 64 files reference `ThemeColor` or `WindowTheme`, and 56
of them use nothing else from the domain. 57 of the 64 are in `Ody`,
`OdyApplication` outside Themes and Toasts, or `OdyPersistence`, which
depend on `OdyDomain` whatever a file imports. A theme values target would
free the seven shared files of Themes and Toasts. Themes edits a Space's
theme for Spaces, and Toasts is a queue with a colour. Neither owns rules
that gain from building alone, so the values stay in `OdyDomain` and no
theme target was added.

### What a target reaches

A shared file of Media could name every `package` declaration of
`OdyApplication` and `OdyDomain`, 330 files, and both collection packages.
It can now name the four files of `OdyIdentity`. The same holds for the
other six that depend on it. AdBlocker, LiveFolders and Updates reach no
target.

| Check | Result |
| --- | --- |
| Membership | `swift package describe` assigns each of the 857 files to one target |
| Alone | Each of the eleven new targets builds in an empty build directory. A feature target compiles itself and `OdyIdentity`, or itself |
| Declared and used | The 15 libraries declare 31 edges between them, where four declared six. The index shows each one used |
| Undeclared | No file references a module its target does not declare, and none names a module it does not import |
| Shape | No cycle, no `@_exported`, no `public`. `OdyApplication` declares the four feature targets its own files name and no other |
| Symbols | The 857 files define the same 35,230 symbols and make the same 43,785 references to the same files as before |

### What a change rebuilds

One run a side on an 18-core M5 Pro with Swift 6.4, each in a new build
directory with the packages already fetched, building `OdyStub`. The edits
were cumulative: a body in `MediaTray.swift`, a new `package` member of
`MediaTray`, a new member of `Tab`, then a new member of `Identifier`.

| Build | Debug before | Debug after | Release before | Release after |
| --- | --- | --- | --- | --- |
| Clean | 25.9 s | 23.6 s | 78.4 s | 75.7 s |
| Nothing changed | 1.1 s | 1.2 s | 1.1 s | 1.2 s |
| A Media body | 3.0 s | 2.0 s | 17.7 s | 3.3 s |
| A Media interface | 7.0 s | 6.1 s | 60.4 s | 43.5 s |
| A domain interface | 8.3 s | 8.4 s | 63.6 s | 61.9 s |
| An identifier interface | 9.1 s | 9.8 s | 63.8 s | 62.2 s |

A Media edit rebuilt `OdyApplication`, and its interface also
`OdyPersistence`. It now rebuilds `OdyMedia` and, for an interface, `Ody`.
The release gain is `OdyApplication`'s whole-module optimisation, which a
Media edit no longer repeats. A change to `Tab` no longer plans a feature
target. A change to an identifier rebuilds every target, as before.

Clean builds are within the spread between runs: an earlier measurement
of the same trees gave 25.3 and 22.9 seconds in debug and 78.2 and 76.7 in
release. A domain change costs what it did. An identifier change took half
a second longer in debug in both measurements, 9.2 and 9.7 seconds in the
earlier one, for the eight more modules it plans.

### What it costs

- **More modules.** A clean build plans 16 Swift modules where it planned
  five. A build with nothing to do took a tenth of a second longer, and a
  debug build after an identifier change half a second longer.
- **Identifier calls in release.** `Identifier` is generic, and its
  equality, hashing and coding were specialised inside `OdyDomain` when
  both were one module. Across the module line a release build calls the
  unspecialised code, since the default optimisation does not share the
  body of a `package` function. Timed on a scratch executable over the
  release libraries, three alternating runs a side: validating 3,000 tabs
  took 2.28 ms before and 2.42 ms after, 20,000 renames 4.3 and 4.5 ms.
  Lookups were 1 to 2 % slower. Inserts and a set of 3,000 IDs stayed
  within the spread between runs. Nothing was changed for it. `@inlinable` on the four members, or cross-module
  optimisation for the package, would restore it if a path shows the cost.
- **A longer manifest.** `featureModules` adds a line a target. The list of
  shared files stays, for the reason the
  [feature folders](../feature-folders/README.md#targets-and-packaging)
  decision gives.
- **An import a file.** A file that names a feature's type imports that
  feature's module, where `import OdyApplication` covered all of them.

### How Phase 14 was checked

`OdyStub` and `OdyLive` build in debug and release. A debug-only probe,
compiled into scratch copies of the trees before and after and never in
the working tree, ran in renamed copies of both products on their own data
directories, the live one on the mock keychain against a local page server.

| Check | Result |
| --- | --- |
| Rules on fixed inputs | 1,034 rows, the same before and after in both products: the Picture in Picture rule over 11 addresses, four kinds of content and every combination of recording, muted, audible, playing, presented and active; the tray through eight pages, a close and a forgotten page; the states and actions with their coded form; identifiers, records and 14 edits encoded and decoded again; and the rules of the other nine features |
| A window driven through its owners | 20 steps, the same before and after: five pages, a pin, a rename, a split, a second Space, the switcher forward, back and dismissed, then a playing page left, minimised to the tray, muted there, returned to, sent back to its tab and closed. On the live engine the page played a clip it had recorded itself and Chromium's own Picture in Picture window opened and closed |
| Saved state | The records each side saved are the same once fresh identifiers are numbered in order of appearance |
| Relaunch | Each side reopened its own data and the other's: the same records with the same identifiers, and the window under its saved identifier |
| Release | The release executable of each product launched on the data a debug run had saved, stayed up and left the records as they were |

Limits of the check: the probe called the owners, and no pointer or key
reached the copies, so a click on a mini player or a drag of the Picture in
Picture window was not driven. The stub's video is a placeholder. The
relaunches ran without AppKit window restoration, and a relaunched window
had no selected tab before or after the phase. No step was driven in a
release build. Chromium was the official build of the day. The timings are
one run a side, and the release benchmark is a scratch executable, not the
app.

### Left as it was

13 imports name a module their file does not use, as they did before this
phase: `OdyApplication` in eleven native files, `OdyPersistence` in
`ApplicationLaunch+Refusal.swift` and `OdyDomain` in
`WindowLayoutController+Paging.swift`. They are no part of the move and
change no target's dependencies.
