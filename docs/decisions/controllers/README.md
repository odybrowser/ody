# Controllers and data flow

This design record explains the original responsibilities and constraints.
See [feature owners](../../features/feature-owners/README.md) for the implementation.

A controller coordinates a responsibility with a lifetime. A store owns
records and validates edits. A view model exposes what a particular surface
can display. A simple feature can keep its actions and display state together.
Add a separate owner when the lifetime, authority or consumers differ.

## Assembly and teardown

The application root builds shared services once. An owner retains its
children. A child receives the small set of actions, queries and services it
needs through its initializer. Pass a weak delegate or a closure with a weak
capture for calls back to a parent. A child must not keep its window alive.

| Scope | Owns | Ends when |
| --- | --- | --- |
| Application | Space directory, window coordinator, shared services and shutdown | The app terminates |
| Context | Tab store, context services and regular storage connection | The profile is removed or the private context ends |
| Window | Selection, command routing, overlays and feature projections | Window closure succeeds |
| Window and context | Browser, held pages and Peeks | The pair finishes handing off or releasing resources |
| Content | Page creation, event subscription and outstanding page requests | Creation is abandoned or the page ends |
| Surface | Editing, hover, drag and animation | The surface is dismissed or replaced |

Use a small `ControllerLifetime` to retain tasks and cancellation handles.
Start observation once after wiring dependencies. Stop accepting work before
cancelling, resolve outstanding requests and detach observers explicitly.
Make teardown safe to repeat. A task waiting on a stream must not retain
its owner indefinitely. A handoff changes the page’s holder while the
coordinator keeps the subscription.

## Choose the path by what the caller needs

| Need | Path | Example |
| --- | --- | --- |
| Make a decision now | Direct typed call with a result | Decide how to open a navigation request before returning to ODK |
| Read current state | Synchronous scoped query | Can this selection move to the requested folder? |
| Change records | Command to the owning store | Move the selected items and return the committed revision |
| Render | Read-only properties on an `@Observable` view model | Show the active row and its playback indicator |
| Follow an ongoing source | One owned asynchronous sequence per source | Consume a page's events once and route typed updates |
| Await a result | A task owned by the requesting scope | Resolve suggestions for one query generation |

Views send feature actions. The controller resolves the window, context and
target at dispatch. Destructive and delayed actions recheck identity and
eligibility before committing. A menu enabled a moment ago is insufficient
authority. Short synchronous edits run on the main actor with no suspension.
Pass immutable inputs to background work. Revalidate the result on return.

When a `TabStore` commit changes records, the journal receives the change
before the application callback. [ApplicationScope.storesChanged][app]
visits **every open window**. Each `WindowScope.reconcile()` checks local
state against current membership. A nested change requests another pass.

Visiting a window does not imply a redraw. A rename can leave selection
and page bindings untouched while readers of the title refresh through
`StoreObservation`. [Trace a rename](../../programming/state/README.mdx#follow-a-rename)
for the order of notifications. The write queue works independently of views.

[app]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/macOS/ApplicationScope.swift

## Example — Downloads

[Downloads](../../features/downloads/README.md) was the
[first migration](../migration/pilot/README.md). The app owns one Downloads
controller, with one listener per required engine source. It tracks progress,
history and open-on-finish. A profile query supplies eligible contexts.
Treat a missing profile as unavailable. Never silently bind it to the default.

Two windows can show the same download. Each owns its filter, selection and
flyout state. The Library combines download values with captures and a
temporary Archive reader. Dismissing one flyout cancels its preview work.
Completion still reaches both surviving projections and opens the file once.
The [macOS adapter](../feature-folders/README.md) handles Quick Look and file opening.

Keep a concrete dependency when a feature has a single implementation and
no boundary to protect. Avoid introducing a global registry to reach another
feature or a command bus for calls whose owner is known.
