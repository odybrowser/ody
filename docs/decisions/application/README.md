# Application architecture

Open the same Space in two standard windows. Pin a tab in A and it appears
in B. Select it in B and A can still show the selected row, even when B
has taken its page. Three different owners explain what happened.

## Where decisions live

| Question | Source of truth |
| --- | --- |
| Which rows exist? | `ContextStores` orders Space references. Each context’s `TabStore` holds membership, folders, tabs, embedded content and Archive. Favorites and pins belong to a Space. An ordinary list also includes a window ID in its key. |
| What is selected here? | Each `WindowScope` has a `WindowSelection`. It remembers a content ID per Space. The store resolves that destination to a tab. `WindowPresentation` derives panes and focus for this window. |
| Who can act on the page? | `WindowCoordinator` indexes live content and routes page events. A `WindowContextController` holds the browser and pages for one window and context. A native host can attach the view while the page is available there. |

**Membership, selection and a live page can change independently.** Pinning
moves one tab, including all its contents. Selecting a shared destination
can [hand off its page](../../learn/page-ownership/README.mdx) without
editing the tab. If the engine refuses, the previous holder keeps the page.

[ApplicationScope](../../architecture/ui/README.mdx#application-and-shared-state)
connects these owners to storage, the engine, open windows and shared
services such as downloads. `ApplicationStore` keeps application records,
including saved windows and the regular Space directory. A private
context’s records stay in memory.

Use the [vocabulary](../vocabulary/README.md) for terms,
[tab composition](../tab-composition/README.mdx) for a split example and
[UI architecture](../../architecture/ui/README.mdx#window-scope) to find
the owner in Swift.

## Dependency direction

The [SwiftPM dependency map](../../architecture/README.md#target-dependencies)
shows both executables and their libraries. `OdyApplication` uses
`OdyDomain`, `OdyIdentity` and the four feature targets its own files name,
and declares the services its controllers need.
`OdyPersistence` implements the storage interfaces. `Ody` assembles
the native UI and connects the runtime to [ODK](../../architecture/odk/README.mdx).
See [feature folders](../feature-folders/README.md) for the source split.

## A command and its consequences

**Rename a pinned tab.** Follow a single row from Return to the write queue.

1. [TabRow][row] sends `.renameTab(content, to: title)`. The row supplies
   the content ID, so the command can affect a background tab.
2. [WindowSidebarCommands][commands] forwards the request to
   [TabEditing.rename][editing]. It resolves the owning tab and calls
   `commit(.renameTab(tab, to: title))` on its store.
3. [TabStore][store] applies the edit to a copy and checks it. A rejection
   leaves the original untouched. A no-op keeps the revision. A change
   advances it and notifies the journal, callback and stream observers.
4. [StorageCoordinator][storage] queues the regular context’s change.
   The application then checks **every open window**. A rename leaves
   selection intact. Views reading the pin’s name can refresh before
   the [write to disk](../../programming/persistence/README.md).

**Follow the engine back into the window.** After a navigation, a new
page title arrives through Observation. [PageSaving][saving] verifies
that the same page still serves the content before reporting it with
`.reportPage`. The tab’s custom title remains a separate field.

Discrete events, such as a close, travel through [one subscription per
page][events]. The coordinator looks up the current binding at delivery.
After a successful move, the receiving window gets subsequent window
events through that same subscription. [Events and concurrency](../../programming/events/README.md)
explains which requests require an immediate reply.

## Technology choices

Ody uses ordered sets for membership, Identified Collections for embedded
contents and [one domain target](../domain-modules/README.md). Main-actor
stores validate edits. GRDB backs the SQLite databases. The UI uses
SwiftUI and AppKit, with Sparkle for packaged updates.

The [migration](../migration/README.md) retired `WindowModel`,
`SidebarStore` and `SidebarState`. Dia informed the choice of context
stores, embedded tab contents and scoped controllers. Those are Ody
decisions. Static inspection of Dia does not establish performance gains.

[row]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Sidebar/macOS/TabRow.swift
[commands]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Sidebar/macOS/WindowSidebarCommands.swift
[editing]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/TabEditing.swift
[store]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/TabStore.swift
[storage]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/StorageCoordinator.swift
[saving]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/macOS/PageSaving.swift
[events]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/WindowCoordinator+Events.swift
