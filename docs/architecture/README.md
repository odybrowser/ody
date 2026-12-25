# Architecture

Ody owns the native macOS app. Chromium loads and renders pages. The Ody
Development Kit (ODK) and Core connect the two. The same app can also run
on a stub without Chromium.

New to the codebase? [Start with the stub](../learn/README.md), then
[follow a page between windows](../learn/page-ownership/README.mdx).
For a method signature or an event, go to the [ODK reference](../reference/README.md).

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
| [UI](ui/README.md) | Product state, native presentation, windows and user decisions |
| [ODK](odk/README.md) | Swift engine interface, live adapter and stub |
| [Core](core/README.md) | Objective-C++ and C++ adapters, object lifetimes and integration with Chromium |
| [Chromium](chromium/README.md) | Navigation, rendering, networking, storage and browser services |

- `scripts/run.sh --stub` builds `OdyStub` with placeholder pages. It needs
  no Chromium checkout.
- `scripts/run.sh` builds `OdyLive` and bundles it with a Chromium build.
  Core ships inside Chromium Framework, which macOS loads at launch.

### How far does a command travel?

- **Create a Space** in an existing profile. `WindowModel` calls
  `SidebarState.addSpace` to insert the Space and its sidebar roots. The UI
  owns that edit.
- **Go Back** in a live page with history. `WindowModel` calls
  `Page.goBack()`. `ChromiumPage` forwards it through `ODYPage` to
  `PageImpl::GoBack()`, which calls Chromium's navigation controller.
  On the way back up, `pageDidChangeState` tells `ChromiumPage` to refresh
  properties such as `canGoBack`. [Trace the Back command](../guides/go-back/README.md)
  to see what the window does when the page has no history.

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
│     │  ├─ SidebarUI/
│     │  ├─ SpaceCreation/
│     │  └─ …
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
   ├─ architecture/
   ├─ features/
   └─ docusaurus/
```

`chromium/` holds the version pin, build flags and patches. `scripts/build.sh`
downloads Chromium into `.local/chromium/` and links `core/` into that
checkout as `src/ody`.

### Where macOS and Windows would differ

Ody builds for macOS today. A Windows port could split native views by
platform within each feature. In `SpaceCreation/`, both views would share
the same state and actions.

```text
SpaceCreation/
├─ SpaceCreationState.swift
├─ SpaceCreationAction.swift
├─ macOS/
│  └─ SpaceCreationView.swift
└─ Windows/
   └─ SpaceCreationView.swift
```

The shared state would enable **Create Space** once the name contains a
non-whitespace character. Each view would handle focus and keyboard input
on its platform. Sharing the state would first require isolating the AppKit
dependencies in `SpaceStyleEditor`.

App startup and hosting a page in a native window would also depend on the
platform. The choice of live or stub engine is separate.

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

- **Intended architecture** describes the structure Ody will use. It does not
  establish that a feature is implemented.
- **Design decisions** explain the choices Ody has made and their consequences.
- **Open questions** identify choices or contracts still to be defined.
