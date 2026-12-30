# Architecture

The app keeps **one `TabStore` per browser context**. A Space shares its
Favorites and pins across standard windows. Its ordinary tabs belong to
one window each. Every window chooses its own Space and focused content.

A split makes these boundaries visible. It is **one tab** with two to four
destinations. Two windows can select the same pin and focus different
panes. Only one window holds a given live page at a time.

- [Find the owner](../decisions/application/README.md) or [look up a term](../decisions/vocabulary/README.md).
- [Follow a page between windows](../learn/page-ownership/README.mdx) or [trace a rename](../programming/state/README.mdx).
- [Find a source folder](#current-folder-structure) or [check the target dependencies](#target-dependencies).
- [Check a change against both](checks/README.md) with one command.

## Four layers

Each build uses one of the two paths below. Commands and configuration
travel down. Delegates carry events and requests for a decision back up,
and the app replies to the caller.

```text
┌───────────────────────────┐
│ UI · Product features     │
│ Stores and window scopes  │
│ Commands and views        │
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
| [UI](ui/README.mdx) | Shared product state, window behavior, commands and platform-specific views |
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

### What survives a restart?

Both products open a [storage generation](../programming/persistence/README.md).
It contains the application database and one SQLite database per regular
context. Chromium restores navigation sessions separately. A saved tab
can return even if its page history does not. Incognito records stay in memory.

A renderer can also disappear during a session. [Discard recovery](../features/page-lifecycle/README.md)
keeps the page identity. **Proactive optimization is the Memory Saver setting, on by default.**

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
│     │  ├─ Features/
│     │  │  ├─ Application/
│     │  │  ├─ Commands/
│     │  │  ├─ Windows/
│     │  │  ├─ Tabs/
│     │  │  ├─ Storage/
│     │  │  └─ …
│     │  └─ Resources/
│     ├─ OdyIdentity/
│     ├─ OdyDomain/
│     ├─ OdyPersistence/
│     ├─ OdyLive/main.swift
│     └─ OdyStub/main.swift
├─ odk/
│  ├─ Package.swift
│  ├─ Sources/ODK/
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

<a id="where-macos-and-windows-would-differ"></a>

### Shared code and macOS

`OdyApplication` compiles the shared files in `Ody/Features/`. For example,
`Spaces/SpaceCreation.swift` and `Themes/SpaceStyleEditor.swift` hold the
draft and its editing rules. `Themes/macOS/AppKitThemeColors.swift` supplies
native color conversion. Eleven features that use no other feature build their
shared files as a target of their own, such as `OdyMedia` from
`Ody/Features/Media/`. The [feature folder guide](../decisions/feature-folders/README.md)
covers target membership and exceptions. Both products require macOS.
[Windows support](../decisions/platforms/README.mdx) is a proposal.

## Target dependencies

These are the direct dependencies in [ui/Package.swift][ui] and
[odk/Package.swift][odk]. Each indented line names a dependency of
the target above it. The two executables supply different adapters.

```text
OdyLive             OdyStub
├─ Ody              ├─ Ody
└─ ODKLive          └─ ODKStub

Ody
├─ OdyApplication
├─ OdyDomain
├─ OdyIdentity
├─ OdyPersistence
├─ the eleven feature targets
├─ ODK
├─ DomainParser
├─ IdentifiedCollections
└─ Sparkle

OdyApplication
├─ OdyDomain
├─ OdyIdentity
├─ OdyAnalytics
├─ OdyCapture
├─ OdyLinkRouting
├─ OdyProfiles
├─ OdyUpdates
└─ IdentifiedCollections

OdyPersistence
├─ OdyApplication
├─ OdyDomain
├─ OdyIdentity
├─ GRDB
└─ IdentifiedCollections

OdyDomain
├─ OdyIdentity
├─ OrderedCollections
└─ IdentifiedCollections

OdyCapture, OdyDialogs, OdyLinkRouting, OdyMedia,
OdyProfiles, OdySidebarPreviews, OdySwitcher
└─ OdyIdentity

OdyAdBlocker, OdyAnalytics, OdyLiveFolders, OdyUpdates,
OdyIdentity
└─ no target or package

ODKLive             ODKStub
├─ ODK              └─ ODK
└─ ODYCore
```

`OdyDomain` is [one target](../decisions/domain-modules/README.md) for the
records and their edits. `OdyIdentity` holds the typed identifiers every
other target names. A feature target holds the shared files of one feature
folder and depends on `OdyIdentity` at most, so it builds without the
domain, the stores or any other feature. The
[same decision](../decisions/domain-modules/README.md#phase-14--identities-and-feature-targets)
lists the first ten and the features that stay in `OdyApplication`.
`OdyApplication` owns stores, commands and presentation state. It defines
the interfaces that `OdyPersistence` implements with SQLite and the native
app implements with ODK. Neither shared behavior nor persistence imports ODK.

Only `ODKLive` imports `ODYCore`, the Clang module that exposes
`core/objc/ODYCore.h` to Swift. At link time, `Chromium Framework.tbd`
stands in for the framework. That lets contributors compile both products
without a Chromium checkout. Running `OdyLive` requires the framework.

`scripts/check_architecture.py` holds the manifests, the folders and every
import to this map. The [architecture check](checks/README.md) lists its
rules, what it cannot see and how to add a feature that passes.

## How to read this documentation

Use the [UI map](ui/README.mdx#ui-folder-map) for source files,
the [ODK reference](../reference/README.md) for interface contracts and
the [feature notes](../features/README.md) for behavior and verification
limits. The [migration records](../decisions/migration/README.md) preserve
earlier designs, implementation briefs and cleanup evidence.

[ui]: https://github.com/odybrowser/ody/blob/main/ui/Package.swift
[odk]: https://github.com/odybrowser/ody/blob/main/odk/Package.swift
