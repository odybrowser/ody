# ODK

The Ody Development Kit (ODK) is the Swift interface between the
[Mac app](../ui/README.md) and its engine. When you click Back, the window
chooses a page. The app can call `page.goBack()` without knowing which
engine is running.

[Look up a protocol](../../reference/README.md) ·
[Trace Back through Core](../../guides/go-back/README.md) ·
[Follow a page between windows](../../learn/page-ownership/README.mdx)

<a id="1-give-the-app-one-swift-engine-interface"></a>

## One interface, two builds

The executable supplies the engine at launch. Both products use the same
UI library. The [target diagram](../README.md#target-dependencies) shows
the dependencies at build time.

| Entry point | What implements `Page` | What Back does |
| --- | --- | --- |
| [OdyLive][live] | [ChromiumPage][chromium] in ODKLive | Asks [Core](../core/README.md) to navigate Chromium’s existing page. |
| [OdyStub][stub] | [StubPage][placeholder] in ODKStub | Moves through an in-memory list of placeholder addresses. |

This distinction matters when debugging. A stub can demonstrate how the
window reacts to an event it emits. When an operation always succeeds in
the stub, the failure path still needs separate verification.

## Choose the object by its lifetime

Imagine opening a work map and a personal timetable in the same window.
They use different profiles. Which object should answer a history query
and which should open an extension popup?

![One application resolves two contexts. Each has its own browser and page in window A.](window-contexts.svg)

The window can retain both pages as you switch Spaces. Only the selected
Space needs to be visible.

1. **Application.** [BrowserApplication](../../reference/browser/README.md#browserapplication)
   runs the engine and resolves each profile and browsing mode to a context.
   It also binds native windows by ID.
2. **Context.** [BrowserContext](../../reference/browser/README.md#browsercontext)
   gives you history and other profile services. Search the work context
   for the map. Switching tabs does not change which context created it.
3. **Window and context.** A [Browser](../../reference/browser/README.md#browser)
   belongs to a particular pairing of the two. Use the one for the selected
   page’s context and window to operate an extension toolbar button.
4. **Page.** A [Page](../../reference/page/README.md) has a native view,
   navigation history and its own identity. Moving it to another window
   preserves its profile. The sidebar tab can survive even after its page ends.

<a id="2-keep-page-identity-state-and-ownership-explicit"></a>

## Follow the lifetime of a page

The context can create a page for the app. The engine can also supply a
page through an [opened or restored event](../../reference/browser/README.md#browserevent).
In either case the UI must find the record that should receive it, or
dispose of a page it cannot use.

| Transition | What the caller must check |
| --- | --- |
| Create | [makePage](../../reference/browser/README.md#browsercontext) can fail. If history was restored, avoid loading the saved address a second time. |
| Present | Attach the native view while it is shown. A background page can remain alive with its view detached. |
| Move | [move(toWindow:)](../../reference/page/README.md#pagemovetowindow) reports success synchronously. The holder changes only on success. |
| Close | A user close can be cancelled. [Wait for the result](../../reference/page/README.md#closing-and-teardown) before removing a page. |
| Restore | Match the engine’s session information to the saved tab. A restored page has a lifetime of its own. |

<a id="3-separate-events-decisions-and-operation-results"></a>

## Commands, observations and replies

The signature tells you how to interact with the engine. The caller also
needs to know when the result becomes meaningful.

| Interaction | Example | What to do |
| --- | --- | --- |
| Command | `page.load(url)` | Observe navigation state to learn what actually loaded. |
| Observable value | `page.committedURL` | Read the last committed address. A pending redirect can still change the destination. |
| Immediate decision | `page.navigationPolicy` | Return the routing decision while the engine waits. |
| Event | `PageEvent.opened` | Adopt the supplied page or drop it. |
| Deferred reply | `PageEvent.dialog` | Present the request and answer once. Stop presenting it if the engine dismisses it first. |

For example, when a pinned map links to a different host, Ody’s [Peek
rules](../../features/peek/README.md) decide how the link should open.
An immediate policy callback and an event delivering a new page have
different jobs. The callback answers the routing question. The event
gives the app an object to manage.

The consumer also depends on the interface. Ody keeps a single event
loop for each page and routes dialogs to its current holder. By contrast,
[Downloads](../../reference/services/README.md#downloads) provides a
separate stream to each reader.

## Adding a capability

Choose the narrowest scope the engine actually supports. For example,
the [ad blocker](../../features/ad-blocker/README.md) applies rules to
every profile, whereas the [download directory](../../reference/services/README.md#browsercontextpreferences)
belongs to a profile.

Define the Swift operation in the appropriate [protocol family][odk].
Describe what happens if its target disappears, who must answer a request
and how observation ends. Implement the live and stub paths, then document
any difference next to the contract. Keep native object lifetimes in Core,
Swift translation in ODK and user decisions in the app.

[odk]: https://github.com/odybrowser/ody/tree/main/odk/Sources/ODK
[live]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyLive/main.swift
[stub]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyStub/main.swift
[chromium]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKLive/ChromiumPage.swift
[placeholder]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKStub/StubPage.swift
