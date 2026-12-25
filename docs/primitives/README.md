# Primitives and ownership

Three objects can represent the same destination. A **tab** is a record
the user organizes. A **page** is a live engine object with navigation
history. A **view** presents the page in a native window.

A tab can exist before its page is created. A page can stay alive while
its view is detached. Restoring the tab later can give it a different
page. Start with the lifetime your change needs.

## Who owns what?

| Scope | Type | What it owns or represents |
| --- | --- | --- |
| Application | [ApplicationDelegate][app] | Connects the engine, shared store and native windows. |
| Shared model | [SidebarStore][store] | Holds the current `SidebarState`, coordinates edits and schedules saves. |
| Stored records | [SidebarState][state] | Profiles, Spaces and the tree of containers, folders, splits and tabs. |
| One window | [WindowModel][window] | Selection, presentation, pending creation and the live pages it holds. |
| Profile and browsing mode | [BrowserContext](../reference/browser/README.md#browsercontext) | Engine environment for creating pages and using services. |
| Window and context | [Browser](../reference/browser/README.md#browser) | Engine-side window for one context. |
| One live destination | [Page](../reference/page/README.md) | Navigation history, observable engine state, commands, events and a native view. |

A window can use several contexts over its lifetime. Conversely, two
windows can use the same context and still have separate selections.
The [ODK object diagram](../architecture/odk/README.mdx#choose-the-object-by-its-lifetime)
shows why a browser and a window have different scopes.

## Which ID should you use?

Several IDs have the same Swift type. A correct `UUID` can still point to
the wrong kind of object.

- **Edit a saved record.** Use the tab ID. A tab item and its `SidebarTab`
  share that ID. Pinning the tab can change its parent without changing it.
- **Send a window command.** Use the target window’s ID. A tab can appear
  in two windows with different selections.
- **Route an engine event.** Use the reporting page’s ID. Resolve its
  current holder when the event arrives, since it might have moved.
- **Recover navigation history.** Use the engine’s session information.
  A tab’s UUID and a page’s UUID cannot stand in for it. See
  [session recovery](../programming/persistence/README.md).

## Trace a lookup

In a `WindowModel`, these lookups answer different questions.

```swift
let tab = state.tree.tab(tabID)
let page = pages[tabID]
```

The first reads a value from the shared tree. The second looks in just
this window’s dictionary. If the tab exists and the page is absent, the
page may be held elsewhere, still being created or unloaded. Do not
delete the tab or create a second page based on that lookup alone.
[ensurePage][ensure] checks for an existing holder and a pending creator.

## What does “content” mean?

In the current implementation a split contains separate tabs. The UI
redesign proposes one tab containing several independently identified
destinations, called *contents*. That distinction matters when discussing
future ownership. Today `WindowModel.pages` is keyed by tab ID. The
[tab composition proposal](../decisions/tab-composition/README.mdx) explains
what would need to change.

Continue with [the shared sidebar tree](sidebar/README.md) and
[window selection and live pages](windows/README.md).

[app]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/ApplicationDelegate.swift
[store]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SidebarStore.swift
[state]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SidebarState.swift
[window]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/WindowModel.swift
[ensure]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3708-L3739
