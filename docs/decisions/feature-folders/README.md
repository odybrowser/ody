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

[ui/Package.swift][manifest] splits one source tree between two targets.

- `OdyApplication` starts at `Sources/Ody/Features` and excludes
  `nativeFeatureFolders`. It depends only on `OdyDomain`.
- `Ody` starts at `Sources/Ody` and excludes the files listed in
  `sharedFeatureSources`. It also owns the resources. Direct ODK imports
  belong on this side of the boundary because ODK exposes AppKit types.

When adding a shared file, include it in `sharedFeatureSources`. When
adding a feature’s first native folder, include it in `nativeFeatureFolders`.
Check that SwiftPM assigns each file to exactly one target. Keep resources
and the framework runpath intact in both products.

**Exceptions worth knowing.** `Sessions/` and `Transfers/` contain shared
code only. `Controls/macOS/` and `LegacyImport/macOS/` are native only.

The `macOS/` folders also contain service adapters.
`Windows/macOS/ODKEngine.swift` adapts ODK to `LiveEngine` and
`Storage/macOS/BrowserStorage.swift` connects the application to persistence.
Some product work, including `Tabs/macOS/TabEditing.swift` and
`Windows/macOS/PageSaving.swift`, also uses ODK and builds into `Ody`.

At [`90cdb73d`](https://github.com/odybrowser/ody/tree/90cdb73d/ui/Sources/Ody),
41 Swift files in `Sources/Ody/` sit outside `Features/`. Six are at the
root, including `AppEngine.swift` and `MainMenu.swift`. The others span
16 code folders, including `PreferencesFeature/` and `WindowContents/`.
All belong to `Ody`.

`OdyDomain` and `OdyPersistence` have their own source roots alongside
`Ody/`. The [target map](../../architecture/README.md#target-dependencies)
shows the full dependency graph. Shared source placement alone says
nothing about whether a Windows build works.

[manifest]: https://github.com/odybrowser/ody/blob/main/ui/Package.swift

## File boundaries

Give each file one responsibility. Aim for 50–150 lines when practical,
review cohesion near 250 and normally split above 300. Avoid 500-line files.
Separate operations that change for different reasons. Moving a large
controller's methods into extensions while retaining shared mutable state
leaves its ownership problems in place.

The migration briefs asked contributors to move rationale out of code and
into design and feature notes. Follow the
[repository guidance](https://github.com/odybrowser/ody/blob/main/AGENTS.md)
for changes today.
