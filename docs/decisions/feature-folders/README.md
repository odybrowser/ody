# Feature folders and platforms

Start with the feature. Keep its portable behavior in the parent directory.
Create a `macOS/` child with the first Mac-specific implementation. The
following is the proposed [Downloads pilot](../migration/pilot/README.md).

```text
Features/
└─ Downloads/
   ├─ DownloadsController.swift
   ├─ DownloadsViewModel.swift
   ├─ DownloadsAction.swift
   └─ macOS/
      ├─ DownloadsFlyout.swift
      ├─ DownloadRow.swift
      └─ DownloadFileActions.swift
```

The same folder rule applies to native application assembly, page hosts and
shared UI controls. Create a Windows child only when there is Windows code
to put in it. Keep shared logic out of both platform directories.
The [UI folder map](../../architecture/ui/README.mdx#platform-specific-folders) shows
both branches. See [Windows support](../platforms/README.mdx)
for the engine and build constraints.

## How to split a mixed file

Ask which decision another platform would have to reproduce. Express it
with portable values and actions. Pass the native result back as a value
when a decision depends on a platform capability.

| Existing area | Keep in the parent | Put under `macOS/` |
| --- | --- | --- |
| Downloads | Progress, filtering, completion policy and selected item | SwiftUI flyout, Quick Look and opening files |
| Command bar | Ranking, grouping, identity and cancellation | `NSImage` lookup, text input, responder handling and animation |
| Sidebar drag | Permitted destinations, ordering and folder depth | Pointer geometry, drag session, hit testing and feedback |
| Space creation | Name validation, theme values and editing actions | AppKit color conversion in `SpaceStyleEditor`, swatches and gestures |
| Tab presentation | Pane order, focus intent, availability and transitions | `NSView` attachment, fullscreen choreography and first responder |

A portable view model may describe an icon by key. Resolving a native image
belongs to the renderer. Importing a wrapper around AppKit in the parent
would still couple the shared logic to macOS.

## Targets and packaging

Folder placement describes ownership. SwiftPM target membership enforces
[dependency direction](../application/README.md#dependency-direction).
Keep the targets in `ui/Package.swift`. Assign disjoint source lists or
exclusions where a feature spans targets. Check the resolved package graph
and compiled sources for duplicate, missing and unhandled files in PR 01.

- `OdyDomain` owns portable values and validation. `OdyApplication` depends
  on it and owns controller behavior and capability interfaces.
- `OdyPersistence` implements the storage interfaces. Add it when the
  migration introduces the writer.
- `Ody` owns native code and supplies adapters to the application. Existing
  ODK exposes AppKit types including `NSView`, so keep direct ODK imports
  outside the portable targets. Live and stub continue to enter through
  `OdyLive` and `OdyStub`.
- Preserve `Ody_Ody.bundle`, copied resources and the Sparkle runpath.
  Build both executables and verify bundled assets from the packaged app.

A successful Mac build establishes that the targets work together there.
A Windows port still needs its own host, engine bindings, build and runtime
verification.

## File boundaries

Give each file one responsibility. Aim for 50–150 lines when practical,
review cohesion near 250 and normally split above 300. Avoid 500-line files.
Separate operations that change for different reasons. Moving a large
controller's methods into extensions while retaining shared mutable state
leaves its ownership problems in place.

Write no code comments. Remove existing comments when refactoring a file,
including documentation comments and section markers. Retain required tool
directives and legal notices. Put rationale in the relevant design or
feature guide. Use clear names and small operations for local intent.
