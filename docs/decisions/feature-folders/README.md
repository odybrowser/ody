# Feature folders and platforms

Start with the feature. Keep its portable behavior in the parent directory.
Create a `macOS/` child with the first Mac-specific implementation. [Downloads](../../features/downloads/README.md) spans two targets.

```text
Features/Downloads/
├─ DownloadsController.swift
├─ DownloadsQueries.swift
├─ DownloadsAction.swift
└─ macOS/
  ├─ DownloadsFlyout.swift
  ├─ DownloadRow.swift
  └─ DownloadFileActions.swift
```

The [UI folder map](../../architecture/ui/README.mdx#ui-folder-map)
links to source files. `Features/Windows/` is the **browser window
runtime**. Its `macOS/` child hosts actual Mac windows. There is no
Windows operating system target. See the [port proposal](../platforms/README.mdx).

## How to split a mixed file

Ask which decision another platform would have to reproduce. Express it
with portable values and actions. Pass the native result back as a value
when a decision depends on a platform capability.

| Existing area | Shared responsibility | Native responsibility |
| --- | --- | --- |
| Downloads | Progress, filtering, completion policy and selected item | SwiftUI flyout, Quick Look and opening files |
| Command bar | Ranking, text matching and empty query order | `NSImage` lookup, text input, responder handling and animation |
| Sidebar drag | Permitted destinations, ordering and folder depth | Pointer geometry, drag session, hit testing and feedback |
| Space creation | Name validation, theme values and editing actions | `AppKitThemeColors`, swatches and native input |
| Tab presentation | Pane order, focus intent, availability and transitions | `NSView` attachment, fullscreen choreography and first responder |

A portable view model may describe an icon by key. Resolving a native image
belongs to the renderer. Importing a wrapper around AppKit in the parent
would still couple the shared logic to macOS.

## Targets and packaging

[ui/Package.swift][manifest] splits one source tree between the native
target, the shared application target and eleven feature targets.

- `OdyApplication` starts at `Sources/Ody/Features` and excludes
  `nativeFeatureFolders` and the folders of `featureModules`. It depends on
  `OdyDomain`, `OdyIdentity` and the five feature targets its files name.
- Each entry of `featureModules` makes a target from one feature folder
  without its `macOS/` child: `OdyMedia` from `Features/Media/`.
- `Ody` starts at `Sources/Ody` and excludes the files listed in
  `sharedFeatureSources`. It also owns the resources. Direct ODK imports
  belong on this side of the boundary because ODK exposes AppKit types.

When adding a shared file, include it in `sharedFeatureSources`, whichever
target builds it. When adding a feature’s first native folder, include it in
`nativeFeatureFolders`. Check that SwiftPM assigns each file to exactly one
target. Keep resources and the framework runpath intact in both products.
`scripts/check_architecture.py` checks the lists, the assignment and the
resources against the files, and the
[architecture check](../../architecture/checks/README.md#add-a-feature)
walks through a new feature.

`sharedFeatureSources` stays a list of files. `Ody` can only leave them out
by name: SwiftPM's `exclude` takes no pattern, and giving `Ody` a `sources`
list of its `macOS/` folders builds the same 502 files but warns on every
build that the other 293 are unhandled.

### Feature targets

A feature folder's shared files become a target when three things hold.

- They reference no other feature folder and nothing of `OdyDomain` beyond
  the identifiers, so the target depends on `OdyIdentity` or on nothing.
- They own a state machine or a set of rules worth building and reading
  alone, and are more than a helper or two.
- No change to the code is needed: no new protocol, no moved type and no
  wider access than `package`, which they already had.

| Target | Folder | Depends on | Holds |
| --- | --- | --- | --- |
| `OdyAdBlocker` | `AdBlocker/` | Nothing | Settings, exclusions and the block list cache |
| `OdyAnalytics` | `Analytics/` | Nothing | The usage data events, their once-a-day rules, the queue and the stored choice |
| `OdyCapture` | `Capture/` | `OdyIdentity` | The capture commands, file names, notices and session |
| `OdyDialogs` | `Dialogs/` | `OdyIdentity` | A page's pending requests and the permission prompt |
| `OdyLinkRouting` | `LinkRouting/` | `OdyIdentity` | Air Traffic Control rules, link outcomes, sign-in flows and the page locks |
| `OdyLiveFolders` | `LiveFolders/` | Nothing | The GitHub folder, its rows and refresh policy |
| `OdyMedia` | `Media/` | `OdyIdentity` | The Picture in Picture rule, its states and the mini players' tray |
| `OdyProfiles` | `Profiles/` | `OdyIdentity` | Profile names and what blocks a deletion |
| `OdySidebarPreviews` | `SidebarPreviews/` | `OdyIdentity` | Calendar events, the refresh gate and sign-in flows |
| `OdySwitcher` | `Switcher/` | `OdyIdentity` | The recent-tab switcher |
| `OdyUpdates` | `Updates/` | Nothing | Update state, the banner and the unattended restart rules |

Each builds alone with `swift build --target OdyMedia` and imports
Foundation, Observation and `OdyIdentity` at most. The files that use a
feature import its module by name: `import OdyMedia`. No module re-exports
another. The [architecture check](../../architecture/checks/README.md#dependencies)
holds each target to this.

To add one, check the three conditions against the compiler's index as the
[domain modules decision](../domain-modules/README.md#how-it-was-measured)
does, add a line to `featureModules` with its dependencies, and add the
name to `applicationFeatureModules` if a file of `OdyApplication` names
one of its types. Then add the import to each file that names one.

The other shared features stay in `OdyApplication`. Peek, Little Ody,
Developer and Navigation contribute a command enum to `WindowCommand` and
take `CommandHandling` back from Commands, so they and Commands are one
unit. Themes and Toasts use the theme values of `OdyDomain`. Application is
what the layer's own controllers stand on: `ControllerLifetime`,
`ChangeFlag` and the quit sequence, which Downloads and Archive use.
Settings and Extensions hold two short files each. Every remaining feature
uses the stores.

**Exceptions worth knowing.** `Sessions/` and `Transfers/` contain shared
code only. `Controls/macOS/`, `LegacyImport/macOS/` and `ToolTips/macOS/`
are native only.

The `macOS/` folders also contain service adapters.
`Windows/macOS/ODKEngine.swift` adapts ODK to `LiveEngine` and
`Storage/macOS/BrowserStorage.swift` connects the application to persistence.
Some product work, including `Tabs/macOS/TabPageActions.swift` and
`Windows/macOS/PageSaving.swift`, also uses ODK and builds into `Ody`.

`Sources/Ody/` holds `Features/` and `Resources/` and nothing else. At
[`90cdb73d`](https://github.com/odybrowser/ody/tree/90cdb73d/ui/Sources/Ody),
41 Swift files sat outside `Features/`: six at the root, including
`AppEngine.swift` and `MainMenu.swift`, and the others in 16 code folders,
including `PreferencesFeature/` and `WindowContents/`. Phase 11 moved each
into the feature that owns it. A new file starts in a feature folder.

The resources stay in `Sources/Ody/Resources/` and belong to `Ody`, so
`Bundle.module` is read on the native side only. A portable rule takes the
bytes: `Tabs/macOS/TidyTitleRules+Bundled.swift` reads
`web_content_behavior.json` and `Tabs/TidyTitleRules.swift` decodes it and
applies the rules.

`OdyIdentity`, `OdyDomain` and `OdyPersistence` have their own source roots
alongside `Ody/`. The [target map](../../architecture/README.md#target-dependencies)
shows the full dependency graph. Shared source placement alone says
nothing about whether a Windows build works.

[manifest]: https://github.com/odybrowser/ody/blob/main/ui/Package.swift

## What stays under `macOS/`

Phase 11 left 278 files in feature parents and 510 in the 35 `macOS/`
folders. Phase 13 moved the tab owners and the page locks, which left 287
and 504. Phase 13B moved split editing, the auto-archive sweep and two tab
rules, which leaves 293 and 502. Phase 14 moved no file between a parent
and its `macOS/` folder: of the 293, 250 build into `OdyApplication` and 43
into the feature targets. A file is native for one of four reasons. Only
the first is about the Mac.

| Reason | Files | What moving one takes |
| --- | --- | --- |
| Mac views, controllers and Apple frameworks | 398 | Nothing. Another platform writes its own |
| ODK calls, with no Mac framework | 51 | A narrow protocol in the feature parent that the `macOS/` file answers with ODK |
| Persistence wiring | 16 | A storage protocol in the parent. Four of these also call ODK |
| Foundation only, tied to native files | 37 | The cluster it belongs to moves first |

**ODK calls.** ODK exposes AppKit types, so a file that imports it builds
into `Ody` whatever else it does. Two owners show the way out.
`AdBlocker/BlockListEngine.swift` is the two calls the ad blocker needs, and
`AdBlocker/macOS/EngineBlockLists.swift` answers them. `LiveEngine` does the
same for page lifecycle through `Windows/macOS/ODKEngine.swift`. The rest
keep their rules beside the calls: ten files in `Windows/macOS/`, including
`WindowHosting`, `RestoredPages` and `WindowFront`; `TabPageActions` in
`Tabs/macOS/`; the download relays; the import runs; the page request
centre in `Dialogs/macOS/`. Each needs its owner's engine protocol before
its rules can move, which is engine integration work and not a change of
folder.

**The tab owners.** Phase 13 took that step for one cluster. `TabOpening`,
`TabSwitching` and `TabClosing` hold `any TabPages`, the page operations in
`Windows/TabPages.swift`, and `Windows/macOS/WindowPages+TabPages.swift`
answers them from the window's pages and the coordinator. `PageLocks` in
`LinkRouting/` is keyed by `PageID` and takes the registrable-domain lookup
as a closure. `Tabs/TabEditing.swift` keeps the edits that only write a
record, and `Tabs/macOS/TabPageActions.swift` keeps the actions that read or
change a live page. The [window runtime note](../../features/window-runtime/README.md#tab-owners)
has the interface and what stays native beside it.

**Split editing, auto-archive and two tab rules.** Phase 13B moved four
more owners the same way.

| Owner, in its feature parent | What it asks for | Answered in `macOS/` by |
| --- | --- | --- |
| `Presentation/SplitEditing.swift` and `SplitEditing+Tabs.swift` | `TabPages`, with `liveAddress(of:)` added | `WindowPages` |
| `Archive/AutoArchive.swift` | `AutoArchiveHost`, four members in `Archive/AutoArchiveHost.swift` | `Archive/macOS/StoreAutoArchiveHost.swift` |
| `Tabs/SavedAddresses.swift` | `TabPages`, with `loadLive(_:in:)` added | `WindowPages` |
| `Tabs/TabDuplication.swift` | Nothing. The caller passes the page's address and title | `Tabs/macOS/TabPageActions.swift` |

`TabPageActions` keeps what reads or changes a page object: the clone of a
duplicated tab, the favicon of a replaced pinned address, a pane's page
moved to a new tab, mute and sharing. The notes on
[split editing](../../features/presentation/README.md#editing-a-split),
[automatic archiving](../../features/tab-model/README.md#automatic-archiving)
and the [tab owners](../../features/window-runtime/README.md#tab-owners)
have each interface.

**Site settings stay native.** `Navigation/macOS/SiteSettingsController.swift`
is 33 lines. Its rules are four: the popover is offered on `http`, `https`
and `chrome` pages, a page that is not secure lists no setting, automatic
picture-in-picture is always listed and reads as allowed unless it was
blocked, and a toggle writes `block` over an allowed value and `allow` over
any other. Every value in them is ODK's: `SiteSetting`, the 37 cases of
`SiteSettingType`, `SiteSettingValue` and the page's `SecurityLevel`. A
boundary would be a portable copy of those enums with a mapping in each
direction, more code than the rules, and a second list to keep in step with
ODK at each Chromium update. It moves when ODK's values can be imported
without AppKit, which is a change to ODK's modules.

**Persistence wiring.** `Storage/macOS/` and the legacy importer in
`LegacyImport/macOS/` open the databases, and
`Application/macOS/ImportedPreferences.swift` reads imported settings.
`OdyApplication` does not depend on `OdyPersistence`, so they stay.

**Foundation only.** These import nothing native and still name a type that
does.

- The reader of `sidebar.json` and `windows.json`, ten files in
  `LegacyImport/macOS/`. It runs once on a Mac that had an older Ody and
  feeds the importer, which is persistence wiring.
- The Google and Outlook preview clients, eleven files in
  `SidebarPreviews/macOS/`. Their credentials use POSIX file calls in
  `PreviewCredentials.swift`, and sign-in uses CryptoKit and Network.
- `KeyBinding`, `KeyBindingsClient` and `Settings/macOS/ShortcutDescriptions.swift`.
  A shortcut holds `NSEvent.ModifierFlags`, so the binding model needs a
  portable modifier set first.
- Extensions of native owners, as `StoreLiveFolders+Choices`. They follow
  their owner, as `SplitEditing+Tabs` did in Phase 13B.
- Application assembly: `ApplicationFeatures`, `QuitPeekArchive`,
  `OpenWindows`, `OtherWindows` and `EngineOptimizer` name the application
  and window scopes.
- Native lookups by design: `Tabs/macOS/TidyTitleRules+Bundled.swift` reads
  the bundle, `Library/macOS/LibrarySection+Symbol.swift` names SF Symbols
  and `Spaces/macOS/SpaceEditorController+Theme.swift` reads a default that
  holds an `NSColor`.

One portable file, `LittleOdy/LittleSession.swift`, imports CoreGraphics:
a saved window frame is `Codable` through `CGPoint` and `CGSize`, and on a
Mac those conformances belong to CoreGraphics. Foundation on other
platforms provides them. `LittleFrames.swift` and `LittleController.swift`
imported it too until Phase 12. The first did not need it, and the second
writes `CGRect()` where it wrote `CGRect.zero`. The import is one of the two
[exceptions](../../architecture/checks/README.md#exceptions) the
architecture check allows in portable code.

## File boundaries

Give each file one responsibility. Aim for 50–150 lines when practical,
review cohesion near 250 and normally split above 300. Avoid 500-line files.
Separate operations that change for different reasons. Moving a large
controller's methods into extensions while retaining shared mutable state
leaves its ownership problems in place.

A split has to leave each part with its own state. `MainMenu.swift` became
one file for each menu in `Commands/macOS/Menus/`, and the Shortcuts pane
one file for each view in `Settings/macOS/`.

## Comments and tests

Source files carry no comments. A decision and its reason, often "as Arc
does", go into the feature's note under
[Decisions that moved with their members](../../features/preferences/README.md#decisions-that-moved-with-their-members),
or into a decision record. Keep only what a tool or a licence needs: a
directive such as `// swift-tools-version` or `// swift-format-ignore`, and
a legal notice. When you refactor a file, remove its comments and carry
what they say into the note. Files nobody has refactored keep theirs until
then.

No unit tests for now. Verify a change on the stub and on the live engine
as [CONTRIBUTING.md](https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md)
describes. The
[repository guidance](https://github.com/odybrowser/ody/blob/main/AGENTS.md)
has the same rules for agents.
