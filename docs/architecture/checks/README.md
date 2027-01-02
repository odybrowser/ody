# Architecture check

One command checks that a file is in the folder its target expects, that
[ui/Package.swift][ui] lists it, and that no target or file reaches a module
the [target map](../README.md#target-dependencies) keeps from it.

```sh
scripts/check_architecture.py
```

It needs Swift 6 and Python 3.9 or newer, which Xcode provides. It builds
nothing, downloads nothing and needs no Chromium checkout, and takes about
two seconds. It prints one line when the tree is clean and exits with 1 when
it finds a violation. Each finding names the file or manifest, what is
wrong and what to change:

```text
ui/Sources/Ody/Features/Media/MediaTray.swift:1: OdyMedia is portable and imports AppKit
    Portable code imports Foundation, Observation and its target's declared dependencies. Keep the
    decision here on plain values and move the AppKit half to Features/Media/macOS/, which builds
    into Ody. A module that ships with Swift on every platform goes in PORTABLE_SYSTEM_MODULES in
    scripts/architecture/rules.py.
```

Run it before you commit a change that adds, moves or renames a Swift file,
or that edits a `Package.swift` or an import.

## On a pull request

[architecture.yml][workflow] runs the same command for every pull request
and every push to `main`, on a hosted Linux runner with the Swift toolchain
the runner image ships. The job reads the repository and has no other
permission. A finding fails the job and appears as an annotation on the
file. The job has no path filter, so it reports on every pull request and
can be made a required check in the repository settings without leaving
other pull requests waiting.

The job compiles nothing. Build `OdyStub` and `OdyLive` on a Mac as
[verification](../../guides/verification/README.md) describes.

## What it reads

- **The manifests as SwiftPM evaluates them.** `swift package dump-package`
  gives each target's dependencies and `exclude` list for `ui` and `odk`,
  and `swift package describe` gives the files SwiftPM assigns to each
  target. `sharedFeatureSources`, `nativeFeatureFolders` and
  `featureModules` are read through those lists, so the check holds no copy
  of them and no count of files.
- **The source tree** under `ui/Sources` and `odk/Sources`.
- **Each file's imports.** A small lexer skips comments, string literals
  and `#/…/#` regex literals, and reads the attributes and the `#if` blocks
  around an import. It reads every branch of an `#if`, so the result is the
  same on a Mac and on Linux.
- **The rules** in [scripts/architecture/rules.py][rules]: what each target
  may depend on, the modules portable code may import, and the exceptions.

## Placement

| Rule | Finding when it breaks |
| --- | --- |
| `ui/Sources/Ody/` holds `Features/` and `Resources/` | The file or folder is outside every feature folder |
| A Swift file sits in a feature folder, never directly in `Features/` | The same |
| A file in a feature's own folder is portable: `sharedFeatureSources` lists it, and it builds into `OdyApplication` or the feature's target | The file is portable and not listed |
| A file under `Features/<Feature>/macOS/` builds into `Ody` | `<Feature>/macOS` is not in `nativeFeatureFolders`, or the file is listed as shared |
| `macOS/` is a direct child of the feature folder | The folder is not a feature's `macOS/` folder |
| Every entry of the three lists names something on disk, once | The entry is stale, repeated or under the wrong feature. The finding says where the file is |
| A feature target is `Ody<Feature>`, declared through `featureModules` | The target and `OdyApplication` both build the folder |
| Every Swift file builds into exactly one target | The file builds into no target, or into two |
| Only Swift sources live outside `Resources/`, and `Ody` declares each resource | The file is no Swift source, or the resource is undeclared |

A feature needs neither half. `Sessions/` and `Transfers/` have no `macOS/`
folder, and `Controls/`, `LegacyImport/` and `ToolTips/` have nothing else.

When a file is unlisted, SwiftPM itself reports overlapping sources and
assigns nothing. The check then prints SwiftPM's message beside the
placement findings and leaves dependencies and imports until they are
fixed.

## Dependencies

A target may declare the dependencies in its row and no other.

| Target | Targets | Packages |
| --- | --- | --- |
| `OdyIdentity` | None | None |
| A feature target, such as `OdyMedia` | `OdyIdentity` | None |
| `OdyDomain` | `OdyIdentity` | OrderedCollections, IdentifiedCollections |
| `OdyApplication` | `OdyIdentity`, `OdyDomain`, feature targets | IdentifiedCollections |
| `OdyPersistence` | `OdyIdentity`, `OdyDomain`, `OdyApplication`, feature targets | GRDB, IdentifiedCollections |
| `Ody` | Every target above | Any that provides neither adapter nor `ODYCore` |
| `OdyLive` | `Ody` | `ODKLive` |
| `OdyStub` | `Ody` | `ODKStub` |
| `ODK` | None | Any |
| `ODKLive` | `ODK`, `ODYCore` | Any |
| `ODKStub` | `ODK` | Any |

The rows above `Ody` are portable. Their packages are named one by one
because a package can need the Mac, as Sparkle does. The native targets may
add a package freely. A product of `odk` is judged by the targets it
provides, so a new product name over `ODYCore` or an adapter opens nothing.

- **A reversed edge** is refused with the direction it should take:
  `OdyDomain` importing `OdyApplication`, or `OdyApplication` importing
  `OdyPersistence`.
- **A declared edge that no file imports** is reported as stale.
  `OdyApplication` declares the feature targets its own files name and no
  other.
- **A target with no row** fails until it has one. A new target is a
  decision to record here and in the target map.
- **The engine boundary.** `ODK` reaches no adapter and not Core. `ODKStub`
  never reaches `ODYCore`. `Ody` runs on both engines, so only
  `OdyLive/main.swift` names `ODKLive` and only `OdyStub/main.swift` names
  `ODKStub`.

## Imports

| Rule | Reason |
| --- | --- |
| A file imports only modules its target declares | A module that arrives through another target is not a declared edge. SwiftPM builds such an import without complaint |
| A portable target imports Foundation, Observation, Dispatch, Synchronization, RegexBuilder and its declared dependencies | Each ships with Swift on every platform |
| No portable file imports ODK | ODK exposes AppKit types. The file asks through a protocol and a file under `macOS/` answers, as `AdBlocker/BlockListEngine.swift` and `AdBlocker/macOS/EngineBlockLists.swift` do |
| Only `ODKLive` imports `ODYCore` | The app reaches Core through ODK's protocols |
| No `@_exported import` | No module re-exports another, so a file's imports say what it uses |
| No file imports its own module | The compiler ignores it with a warning |

An attribute, an access level or an escaped name does not change the rule:
`@preconcurrency import DomainParser`, `private import AppKit` and
``import `AppKit` `` are read as imports of those modules, and
`import struct Foundation.URL` as an import of Foundation.

A platform import inside `#if os(macOS)` or `#if canImport(AppKit)` is
still reported in a portable file. Conditional compilation leaves the Mac
half in the shared file, and the
[feature folders](../../decisions/feature-folders/README.md#how-to-split-a-mixed-file)
decision splits such a file instead. `ui/Sources` has no conditional
compilation.

### Exceptions

Three portable files import a module outside the list. `PLATFORM_IMPORTS` in
[rules.py][rules] names each file with its reason, and the check fails when
an exception no longer matches an import.

| File | Module | Why |
| --- | --- | --- |
| `Features/Capture/CaptureMarkGeometry.swift` | CoreGraphics | A mark's geometry reads `CGRect`'s edges and compares `CGPoint`s. On a Mac those belong to CoreGraphics, and Foundation has them on other platforms |
| `Features/LittleOdy/LittleSession.swift` | CoreGraphics | `WindowFrame` is `Codable` through `CGPoint` and `CGSize`. On a Mac those conformances belong to CoreGraphics, and Foundation has them on other platforms |
| `OdyPersistence/Backups/BackupManifest.swift` | CryptoKit | SHA-256 of a backup file. Foundation has none, and swift-crypto offers the same call on other platforms |

Add one only for a file that stays portable in its decisions. A file that
needs a Mac framework for what it does belongs under `macOS/`.

Name the file that needs the module. A conformance reaches every file of a
target once one of them imports its module, so `LittleSession.swift` also
compiles when only another file of `OdyApplication` imports CoreGraphics.
A member such as `CGRect.zero` needs the import in the file that writes it.

## What it cannot see

These need a reader.

- **A native file that could be portable.** A file under `macOS/` that
  imports Foundation alone may still name a native type.
  [What stays under macOS](../../decisions/feature-folders/README.md#what-stays-under-macos)
  lists the reasons.
- **A type used without its import.** Swift resolves a member through a
  module the file never imports, so a file can use `WindowTheme` through a
  property with no `import OdyDomain`. The check reads import lines. The
  compiler's index shows the rest, as the
  [domain modules](../../decisions/domain-modules/README.md#how-it-was-measured)
  decision measured it.
- **Whether a feature deserves a target.** The three conditions in
  [feature targets](../../decisions/feature-folders/README.md#feature-targets)
  are a judgement. The check holds a target to `OdyIdentity` once it exists.
- **A package's module names.** A product of a remote package is taken to
  provide one module of the same name, which holds for the six packages in
  use. The check fetches no package to learn more.
- **Whether a package builds without the Mac.** A person decides before
  naming it for a portable target.
- **Core and Chromium.** `core/` and the patches follow Chromium's own
  dependency rules and are outside this check.
- **File size and responsibility**, and whether the code compiles.

## Add a feature

A reading list, as an example. The rule goes in the feature's folder and
the view in its `macOS/` child.

```text
ui/Sources/Ody/Features/Reading/
├─ ReadingList.swift
└─ macOS/
   └─ ReadingListView.swift
```

```swift title="Features/Reading/ReadingList.swift"
import Foundation
import OdyIdentity

package struct ReadingList {
    package private(set) var tabs: [TabID] = []

    package init() {}

    package mutating func add(_ tab: TabID) {
        if !tabs.contains(tab) { tabs.append(tab) }
    }
}
```

```swift title="Features/Reading/macOS/ReadingListView.swift"
import OdyApplication
import SwiftUI

struct ReadingListView: View {
    let list: ReadingList

    var body: some View {
        Text("\(list.tabs.count) saved for later")
    }
}
```

With the two files alone the check fails and says what the manifest lacks:

```text
ui/Sources/Ody/Features/Reading/ReadingList.swift: is a portable file that sharedFeatureSources does not list
    Add "ReadingList.swift" to sharedFeatureSources["Reading"] in ui/Package.swift so that it builds
    into OdyApplication and not into Ody. If it needs AppKit, SwiftUI or ODK, move it to
    Features/Reading/macOS/ instead.

ui/Sources/Ody/Features/Reading/macOS: is not in nativeFeatureFolders
    Add "Reading/macOS" to nativeFeatureFolders in ui/Package.swift. Without it OdyApplication
    compiles the folder as well as Ody.
```

Add both entries to [ui/Package.swift][ui], each in its list's alphabetical
place:

```swift title="ui/Package.swift"
let sharedFeatureSources: [String: [String]] = [
    "Reading": ["ReadingList.swift"],
]
let nativeFeatureFolders = [
    "Reading/macOS",
]
```

The check passes and `scripts/run.sh --stub` builds the feature.
`ReadingList` is part of `OdyApplication`, so it may also use the domain
and the stores.

A feature with only a rule needs the first entry alone, and a feature with
only Mac files the second.

**Its own target.** If the rule uses identifiers alone and meets the other
[conditions](../../decisions/feature-folders/README.md#feature-targets),
add a line to `featureModules` and import the module where its types are
named:

```swift title="ui/Package.swift"
let featureModules: [(feature: String, dependencies: [Target.Dependency])] = [
    ("Reading", ["OdyIdentity"]),
]
```

```swift title="Features/Reading/macOS/ReadingListView.swift"
import OdyReading
import SwiftUI
```

Until a file imports `OdyReading` the check reports the edge as stale. Add
`"Reading"` to `applicationFeatureModules` only when a file of
`OdyApplication` names one of its types.

## Change a rule

The rules are the table in [rules.py][rules]. Change a row when the
architecture changes, in the same pull request as the
[target map](../README.md#target-dependencies) and the decision that
explains it. An exception or a new portable module is a line there with
its reason. The checks themselves are one file each beside it: `layout.py`
and `manifest_lists.py` for placement, `membership.py` for SwiftPM's
assignment and `edges.py` for dependencies and imports.

## How the check was checked

At `0d39f128` the check found seven violations in the tree, and Phase 12
fixed them without a baseline.

- `OdyApplication`, `OdyPersistence` and `Ody` imported
  IdentifiedCollections in four files and received it through `OdyDomain`.
  Each now declares the package.
- Three portable files of `LittleOdy/` imported CoreGraphics.
  `LittleFrames.swift` did not need it. `LittleController.swift` needed it
  for `CGRect.zero` alone and now writes `CGRect()`, the same rectangle of
  four zeros, which Foundation provides. `LittleSession.swift` needs it
  for the `Codable` conformances of `CGPoint` and `CGSize` in a saved
  window frame, and keeps the import as an exception.
- `BackupManifest.swift` imports CryptoKit, which no document had recorded.
  It is the other exception.

45 disposable changes were then made to a scratch copy of the tree, each
run through the command and thrown away. Eight were valid: a listed
portable file, a new feature in `OdyApplication`, the same feature as its
own target, a feature with one half, a native framework, attributed and
toolchain imports, a package added to `Ody`, and the text of an import
inside a regex literal. All passed. 37 broke one rule each across the
three tables above and all failed, with the file or manifest and the fix
in the message. Three of them came from review: an escaped module name and
a product of `odk` that renames `ODYCore` or an adapter. The reading list above was also added
to the working tree in both forms, checked, built into `OdyStub` and
removed.

`OdyStub` and `OdyLive` build in debug and release with the changes. No
app was launched: the phase adds three declarations of a package the
targets already linked, removes two import lines and writes one zero
rectangle another way.

[ui]: https://github.com/odybrowser/ody/blob/main/ui/Package.swift
[rules]: https://github.com/odybrowser/ody/blob/main/scripts/architecture/rules.py
[workflow]: https://github.com/odybrowser/ody/blob/main/.github/workflows/architecture.yml
