# Architecture

Ody owns the native macOS app. Chromium loads and renders pages. The Ody
Development Kit (ODK) and Core connect the two. The same app can also run
on a stub without Chromium.

Start by finding the owner of the change. The **runtime path** below
shows which objects handle a command. The [folder map](#current-folder-structure)
locates their implementations. The [target diagram](#target-dependencies)
shows what each build links.

For the UI redesign, start with the [product vocabulary](../decisions/vocabulary/README.md)
and [target architecture](../decisions/application/README.md). The [migration plan](../decisions/migration/README.md)
breaks the work into reviewable changes. The diagrams below describe the current build.

## Four layers

Each build uses one of the two paths below. Commands and configuration
travel down. Delegates carry events and requests for a decision back up,
and the app replies to the caller.

```text
┌───────────────────────────┐
│ Ody · native macOS UI     │
│ Spaces, tabs and sidebar  │
│ Windows and settings      │
└─────────────┬─────────────┘
              ▼
┌───────────────────────────┐
│ ODK · Swift protocols     │
│ Models and events         │
└──────┬──────────────┬─────┘
       ▼              ▼
┌─────────────┐ ┌───────────┐
│   ODKLive   │ │  ODKStub  │
└──────┬──────┘ └───────────┘
       ▼
┌─────────────┐
│    Core     │
└──────┬──────┘
       ▼
┌─────────────┐
│  Chromium   │
└─────────────┘
```

| Layer | Responsibility |
| --- | --- |
| [UI](ui/README.mdx) | Product state, native presentation, windows and user decisions |
| [ODK](odk/README.mdx) | Swift engine interface, live adapter and stub |
| [Core](core/README.mdx) | Objective-C++ and C++ adapters, object lifetimes and integration with Chromium |
| [Chromium](chromium/README.md) | Navigation, rendering, networking, storage and browser services |

- `scripts/run.sh --stub` builds `OdyStub` with placeholder pages. It needs
  no Chromium checkout.
- `scripts/run.sh` builds `OdyLive` and bundles it with a Chromium build.
  Core ships inside Chromium Framework, which macOS loads at launch.

### How far does a command travel?

- **Create a Space** in an existing profile. `StoreSpaceRecords` asks
  `ContextStores.addSpace` to commit the Space to that profile's tab store.
  The UI owns that edit.
- **Go Back** in a live page with history. `NavigationController` calls
  `Page.goBack()`. `ChromiumPage` forwards it through `ODYPage` to
  `PageImpl::GoBack()`, which calls Chromium's navigation controller.
  On the way back up, `pageDidChangeState` tells `ChromiumPage` to refresh
  properties such as `canGoBack`. [Trace the Back command](../guides/go-back/README.md)
  to see what the window does when the page has no history.

## Where to start reading

- **How does the app get an engine?** Follow [startup and shutdown](startup/README.md)
  from the executable to the first native window.
- **How is the UI organized?** Review [the application and window scopes](ui/README.mdx)
  and find their [Swift files](ui/README.mdx#ui-folder-map).
- **How does the engine answer?** Compare [page creation paths](odk/README.mdx#from-a-tab-to-a-page)
  and [follow a command or a dialog through Core](core/README.mdx).
- **Who owns a value?** [Primitives](../primitives/README.md) separates
  saved records, window state and live engine objects.
- **What runs after an edit?** Step through [a shared mutation](../programming/state/README.mdx).
- **Where do I add a new operation?** The [development guides](../guides/README.md)
  cover changes within the app and across the engine boundary.

## Current folder structure

The two Swift packages live in `ui/` and `odk/`. Start in either executable's
`main.swift` to see how it supplies the engine, or in `BrowserApplication.swift`
for the protocols both engines implement. `odk/Sources/ODK` has one file for
each protocol family.

```text
ody/
├─ ui/
│  ├─ Package.swift
│  └─ Sources/
│     ├─ Ody/
│     │  ├─ AppEngine.swift
│     │  ├─ MainMenu.swift
│     │  ├─ Features/
│     │  │  ├─ Application/
│     │  │  ├─ Windows/
│     │  │  ├─ Tabs/
│     │  │  ├─ Storage/
│     │  │  └─ …
│     │  └─ …
│     ├─ OdyDomain/
│     ├─ OdyPersistence/
│     ├─ OdyLive/main.swift
│     └─ OdyStub/main.swift
├─ odk/
│  ├─ Package.swift
│  ├─ Sources/ODK/
│  │  ├─ BrowserApplication.swift
│  │  ├─ BrowserContext.swift
│  │  ├─ Browser.swift
│  │  ├─ Page.swift
│  │  └─ …
│  ├─ Sources/ODKLive/
│  │  ├─ ChromiumPage.swift
│  │  └─ …
│  ├─ Sources/ODKStub/
│  │  ├─ StubPage.swift
│  │  └─ …
│  └─ Sources/ODYCore/
│     ├─ module.modulemap
│     └─ …
├─ core/
│  ├─ public/
│  ├─ objc/ODYCore.h
│  ├─ browser/page_impl.mm
│  └─ …
├─ chromium/
│  ├─ VERSION
│  ├─ patches/
│  └─ …
├─ scripts/
│  ├─ build.sh
│  ├─ run.sh
│  └─ …
└─ docs/
   ├─ learn/
   ├─ architecture/
   ├─ primitives/
   ├─ programming/
   ├─ guides/
   ├─ reference/
   ├─ decisions/
   ├─ features/
   └─ docusaurus/
```

`chromium/` holds the version pin, build flags and patches. `scripts/build.sh`
downloads Chromium into `.local/chromium/` and links `core/` into that
checkout as `src/ody`.

### Where macOS and Windows would differ

Ody builds for macOS today. In the [planned UI layout](ui/README.mdx#platform-specific-folders),
each feature keeps its shared files together. Native implementations
sit directly below them. The Windows branch illustrates a future port.

```text
Features/SpaceCreation/
├─ SpaceCreationState.swift
├─ SpaceCreationAction.swift
├─ macOS/
│  └─ SpaceCreationView.swift
└─ Windows/
   └─ SpaceCreationView
```

The shared state would enable **Create Space** once the name contains a
non-whitespace character. Each view would handle focus and keyboard input
on its platform. Sharing the state would first require isolating the AppKit
dependencies in `SpaceStyleEditor`.

App startup and hosting a page in a native window would also depend on the
platform. The choice of live or stub engine is separate. Follow a query
through the [proposed platform split](../decisions/platforms/README.mdx)
to see which parts of the UI, ODK and Core would need to change.

## Target dependencies

Each arrow means “depends on”. Both executables use the same `Ody` library.
Each entry point supplies one engine adapter. The app and both adapters
depend on the Swift interface in `ODK`.

```text
┌─────────┐
│ OdyLive ├──▶ Ody ─────▶ ODK
└────┬────┘
     └───────▶ ODKLive ─▶ ODK
                  ▼
               ODYCore

┌─────────┐
│ OdyStub ├──▶ Ody ─────▶ ODK
└────┬────┘
     └───────▶ ODKStub ─▶ ODK
```

Only `ODKLive` imports `ODYCore`, the Clang module that exposes
`core/objc/ODYCore.h` to Swift. At link time, `Chromium Framework.tbd`
stands in for the framework. That lets contributors compile both products
without a Chromium checkout. Running `OdyLive` requires the framework.

## How to read this documentation

The architecture chapters describe the current build. Compare the current
UI with the planned [tab composition](../decisions/tab-composition/README.mdx)
and [controller ownership](../decisions/ui-architecture/README.mdx).
Use the [ODK reference](../reference/README.md) for
interface contracts and the [feature notes](../features/README.md) for
observed behavior and verification limits.
