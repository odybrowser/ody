# Primitives and ownership

Four things can represent the same destination. A **tab** is a record
the user organizes. A **content** is one destination inside it: a tab has
one, a split has several. A **page** is a live engine object with
navigation history. A **view** presents the page in a native window.

A content can exist before its page is created. A page can stay alive
while its view is detached. Restoring the tab later can give its content a
different page. Start with the lifetime your change needs.

## Who owns what?

| Scope | Type | What it owns or represents |
| --- | --- | --- |
| Application | [ApplicationScope][app] | Connects the engine, the stores, the storage and the open windows. |
| Every profile | [ContextStores][stores] | Holds one store per context and the ordered directory of shared Spaces. |
| One profile and mode | [TabStore][store] | Holds the context's records and is the only place they change. |
| Stored records | [ContextRecords][state] | Spaces, folders, tabs with their contents, and the Archive. |
| One window | [WindowScope][window] | Selection, presentation and the live pages it holds. |
| Every window | [WindowCoordinator][coordinator] | Which window holds each page, pending creations and handoffs. |
| Profile and browsing mode | [BrowserContext](../reference/browser/README.md#browsercontext) | Engine environment for creating pages and using services. |
| Window and context | [Browser](../reference/browser/README.md#browser) | Engine-side window for one context. |
| One live destination | [Page](../reference/page/README.md) | Navigation history, observable engine state, commands, events and a native view. |

A window can use several contexts over its lifetime. Conversely, two
windows can use the same context and still have separate selections.
The [ODK object diagram](../architecture/odk/README.mdx#choose-the-object-by-its-lifetime)
shows why a browser and a window have different scopes.

## Which ID should you use?

The identities have types of their own, so the compiler catches most
mix-ups. Choosing the right one is still your job.

- **Edit a saved record.** Use the `TabID`, or the `ContentID` for one
  pane's address or mute setting. Pinning the tab changes its parent
  without changing either.
- **Select or show something.** Use the `ContentID`. A window's selection
  names the focused content, and the tab follows from it.
- **Send a window command.** Use the target window’s `WindowID`. A tab can
  appear in two windows with different selections.
- **Route an engine event.** Use the reporting page’s `PageID`. Resolve its
  current holder when the event arrives, since it might have moved.
- **Recover navigation history.** Use the engine’s session information.
  A content’s identity and a page’s identity cannot stand in for it. See
  [session recovery](../programming/persistence/README.md).

## Trace a lookup

In a `WindowScope`, these lookups answer different questions.

```swift
let record = records.content(content)
let page = pages.contents[content]
```

The first reads a value from the stores. The second looks in just this
window’s pages. If the content exists and the page is absent, the page
may be held elsewhere, still being created or unloaded. Do not delete the
tab or create a second page based on that lookup alone.
[WindowCoordinator.ensure][ensure] checks for an existing holder and a
pending creation.

## What does “content” mean?

A tab holds an ordered collection of *content*. A single tab has one
content and a split has one per pane. Every destination has a content
identity, and pages, selection and session links are keyed by it. The
[tab composition decision](../decisions/tab-composition/README.mdx) explains
why.

Continue with [the shared records](sidebar/README.md) and
[window selection and live pages](windows/README.md).

[app]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/macOS/ApplicationScope.swift
[stores]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Spaces/ContextStores.swift
[store]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/TabStore.swift
[state]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Records/ContextRecords.swift
[window]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/macOS/WindowScope.swift
[coordinator]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/WindowCoordinator.swift
[ensure]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/WindowCoordinator+Creation.swift
