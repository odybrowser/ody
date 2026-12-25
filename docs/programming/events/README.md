---
title: Events and concurrency
description: Choose between observed state, event streams, immediate decisions and deferred replies, then cancel and tear them down safely.
---

# Events and concurrency

A page finishes loading. It asks permission to use the camera. Someone clicks a
link and Chromium needs to know what to do with it. All three come from the
engine, but the app has to treat each one differently.

**You will learn**

- which of four mechanisms fits what you need to know
- why a page's event stream has exactly one reader
- which answers must come at once and which can wait for a person
- what to check after every `await`
- how each kind of work ends

## Choose a mechanism

Start from what would go wrong if you missed something.

| You need to know | Use | If you look late |
| --- | --- | --- |
| What is true now | An observed property, such as `page.title` | You see the latest value. Values in between are lost. |
| That something happened | An event stream, such as `page.events` | Read events in the order the stream receives them. |
| What the engine should do, now | A synchronous closure, such as `page.navigationPolicy` | You can't be late. The engine is waiting. |
| What a person decides | A request object, such as `PageDialog` | The request stays open until answered or withdrawn. |

Almost all of this happens on the main actor. ODK's engine protocols are
`@MainActor`, and so are the models that use them.

## Observe state

SwiftUI views need nothing special: a view that reads an `@Observable` property
updates when it changes.

Model and AppKit code uses `withObservationTracking`. It fires **once**, and it
fires **before** the new value is in place. Ody's pattern handles both.
This is [`BrowserWindowController`][window-observe]:

```swift
private func observeLittleMoveMenu() {
    let shown = withObservationTracking {
        model.little?.showsMoveMenu == true
    } onChange: { [weak self] in
        Task { @MainActor in self?.observeLittleMoveMenu() }
    }
    guard let window else { return }
    if shown { littleMoveMenu.show(over: window, model: model) } else { littleMoveMenu.close() }
}
```

- The `Task` waits a turn, so the next read sees the new value.
- Calling the method again tracks the next change.
- Only properties read in the first closure are tracked.
- `[weak self]` lets the observer end with its window.

Because it reads again a turn later, several quick changes can become one
update. That suits a title. It would lose a dialog, which is why dialogs are
events.

### From a page to the sidebar

`WindowModel` [observes each page it installs][observe] and copies the title, URL
and favicon into the shared state. A page can move or be replaced before the
turn comes, so the closure checks that this window still holds *that* page:

```swift
guard let self, let page = pages[tabID], ObjectIdentifier(page) == identity else { return }
save(page, for: tabID)
// …
observe(page, for: tabID)
```

When the page has moved, the observer stops there. The window that received it
started its own in [`install`][install], which also saves what the page already
shows. Tracking reports changes only, so skipping that first save would miss a
title that was set earlier.

## Read an event stream

ODK delivers events as `AsyncStream` values. An active stream can buffer events
before its loop starts. A new subscriber cannot assume it will receive earlier events.

**Use one loop per stream.** Two loops reading the same stream compete for
events. Check which properties create a separate stream for each reader.

| Stream | Readers | Ends when |
| --- | --- | --- |
| [`page.events`][page-events] | One for the page's life, in `WindowModel.listen` | The page closes or is dropped |
| `browser.events` | One per window and profile, in [`ensureBrowser`][ensure-browser] | The window cancels its task |
| [`downloads.events`][downloads] | Any number. Each read of the property makes a new stream. | That reader stops |
| `engine.createdBrowsers` | One for the app, in [`ApplicationDelegate`][created] | The app quits |

For downloads, `.initialized` supplies the full list once the engine has read
its history. [New transfers can arrive earlier](../../reference/services/README.md).
Match them by ID when the snapshot arrives so they only appear once.

### Handle a new page event

[`listen(to:)`][listen] starts one loop when a page is set up. For each event it
looks up the window that holds the page now. To react to an event, add to
[`WindowModel.handle`][handle]. Don't start a second loop.

Adding a new `PageEvent` case touches each layer:

1. Declare the case in [`Page.swift`][page-event], with how often it comes and
   who must answer.
2. Yield it from [`ChromiumPage`][chromium-page], where Core's delegate calls
   arrive, and from `StubPage` if the stub can show it.
3. Handle it in `WindowModel.handle`.
4. Decide what happens **when no window holds the page**. That branch is in
   `listen`.

The fourth step is easy to miss. `handle` ends in `default`, so the compiler
won't remind you about step 3 either.

## Answer at once, or later

### Decide synchronously

Before a link navigates, the engine asks and waits:

```swift
var navigationPolicy: ((URL, OpenDisposition?) -> NavigationPolicy)? { get set }
```

You can't `await` here, show a sheet or fetch anything. Decide from state you
already have. [`routedPolicy`][routed] shows how to act on the decision anyway.
It returns the answer and leaves the work for a later turn:

```swift
Task { [weak self] in self?.openRoutedLink(url, in: route.spaceID, background: background, from: opener) }
return .ignore
```

`.ignore` tells the engine to do nothing. The app then opens the link itself.

With no callback, or no window holding the page, the answer is `.navigate`.
The [live adapter][policy] and `listen` both supply that default.

`canNavigateExternally` works the same way: the engine asks during a swipe, and
no callback means `false`.

### Reply later

A `confirm()` waits for a person. The event carries an object that holds the
reply:

```swift
public func accept(text: String = "", suppress: Bool = false) {
    reply?(true, text, suppress)
    reply = nil
}
```

[`PageDialog`][requests] and the other request types send one answer. After the
reply returns, the request clears its closure and ignores later answers.

A request ends in one of three ways:

| Ending | What you do |
| --- | --- |
| The person answers | Call `accept`, `cancel` or `respond` once |
| The engine withdraws it, with `.dialogDismissed` or `.permissionRequestClosed` | Remove the UI. Don't answer. |
| There is nowhere to show it | Answer with the safe default, where one exists |

The third row matters because **not answering is also a decision**. When no
window holds the page, `listen` accepts a `beforeunload` so the page can go, and
declines to save a password, card or address. A save prompt that is still open
when its window closes is declined in [`dropAll`][drop-all].

### Bridge a callback

Engine calls that answer once become `async` functions. ChromiumPage's
[`insertStyleSheet`][insert] is typical:

```swift
guard let page else { return .frameGone }
return await withCheckedContinuation { reply in
    page.insertStyleSheet(css, inFrame: frame.token) { result in
        reply.resume(returning: StyleSheetResult(rawValue: result.rawValue) ?? .disconnected)
    }
}
```

Every path must resume exactly once. Resuming twice crashes. Never resuming
leaves the caller waiting forever. The guard returns *before* the continuation
exists, so a missing page can't strand anyone.

## Check again after `await`

`@MainActor` stops two pieces of code from running at the same time. It
doesn't stop the world from changing **while you wait**. Tabs close, windows
close and pages move during an `await`.

Page creation is the clearest example. [`ensurePage`][ensure] records a token,
waits, then finds out whether anyone still wants the page:

```swift
let token = UUID()
creating[tabID] = token
// …
Task { [store, id] in
    let made = await context.makePage(windowID: id, restoring: sessionID)
    let owner = store.windows.first { $0.creating[tabID] == token }
    owner?.creating.removeValue(forKey: tabID)
    guard let page = made?.page else { return }
    guard let owner, let tab = store.state.tree.tab(tabID) else { return page.drop() }
    if owner.id != id, !page.move(toWindow: owner.id) { return page.drop() }
    // …
}
```

It covers four outcomes: the engine made no page, nobody is waiting for it, the
tab is gone, or another window took over the request. **A page nobody wants is
dropped**, not ignored. It is live from the moment it is made.

Pick the check that fits your work:

| Check | Use it when | Example |
| --- | --- | --- |
| A token | The request can change hands | `creating[tabID]` |
| A revision number | Only the newest request counts | [`AdBlocker.applyRules`][ad-blocker] |
| The current record | The result belongs to an item that may have changed | [`LiveFolderRefreshes`][live-folder] rechecks the folder's profile and filters |

### Leave the main actor for slow work

File scans and large files don't belong on the main actor. `MediaPage` scans a
folder in a [detached task][media], then checks for cancellation before it shows
the result. `AdBlocker` keeps its lists in a [private actor][ad-cache].

Pass values across, never a `Page` or a model. Return to the main actor before
touching either.

:::warning[Don't run a modal loop inside a task]

Pages work on the main queue, and a main-actor task occupies it until it
suspends. An alert run with `runModal()` inside one can stall every page. Ody
opens its missing-profile alert [from the run loop][run-loop] for this reason. In a task,
prefer a sheet you can `await`.

:::

## Cancel and tear down

Cancelling a task only sets a flag. Your code has to look at it.

```swift
previousExpiry?.cancel()
previousExpiry = Task { [weak self] in
    try? await Task.sleep(for: .seconds(300))
    if !Task.isCancelled { self?.previousTabID = nil }
}
```

`try?` hides the error that a cancelled sleep throws, so the line after runs at
once. Without the check, **cancelling would clear the value early**.

Cancelling also doesn't reach the engine. A continuation keeps waiting for its
callback. If the outside work can be stopped, connect the two, as
[`GoogleCalendarAuthorization`][calendar] does with
`withTaskCancellationHandler`. Its `finish` clears the stored continuation
before resuming, so an answer, a timeout and a cancel can race safely.

### How each piece ends

| Work | Ended by |
| --- | --- |
| A page's loop | `page.close()` once the page agrees, or `page.drop()`. Both finish the stream. |
| A window's browser and download loops | `cancel()` in [`dropAll`][drop-all] |
| Property observers | The weak owner is gone, or the page is no longer the one observed |
| Debounce and timeout tasks | `cancel()` before a new one starts |
| A folder watcher | [`onTermination`][folder-watch], which closes the file descriptor |

`close()` and `drop()` differ. `close()` asks, and the page can refuse with
`.closeCancelled`. `drop()` doesn't ask and sends no `.closed`. Code that must
run in both cases goes **after the loop** in `listen`:

```swift
for await event in page.events { /* … */ }
DevToolsWindowController.pageClosed(pageID)
WebContentReadiness.pageClosed(pageID)
store.urlLocks[pageID] = nil
pictureInPicture.pageClosed(pageID)
```

That loop holds its page strongly on purpose, so it can deliver the last events
after every window has let go. The cost is that a page you neither close nor drop
stays alive. Removing it from a dictionary isn't enough.

## When something goes wrong

| Symptom | Likely cause |
| --- | --- |
| Some events never arrive | A second loop is reading the same stream |
| An observer works once, then stops | It didn't track again after the change |
| An observer sees the old value | It read inside `onChange` instead of a turn later |
| A page hangs on a dialog or permission | A branch neither shows nor answers the request |
| A result appears in the wrong tab or window | Nothing was checked after an `await` |
| A page plays sound with no tab | It was released but never dropped |

The stub helps with ordering, prompts and teardown. It can't show how Chromium
times a navigation or behaves when a renderer dies.

## Check your understanding

You add an event for "the page wants to show a color picker". The engine waits
for a color. The person closes the window while the picker is open.

**What must your code do?**

<details>
<summary>Show the answer</summary>

**Answer the request, or be sure the engine has withdrawn it.** Make it a request
object with a single reply, and choose a safe default, such as cancel.

Then cover three places: `handle` shows the picker, `listen` answers when no
window holds the page, and `dropAll` declines one that is still open. Also add an
event for the engine withdrawing it, if the engine can.

</details>

## What next?

- [Shared state and mutations](../state/README.mdx): where an event's result
  goes.
- [Page reference](../../reference/page/README.md): each member's timing and
  failure cases.
- [Two windows, one live page](../../learn/page-ownership/README.mdx): why events
  look up the holder.

[window-observe]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/BrowserWindowController.swift#L231-L239
[observe]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L4309-L4333
[install]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3821-L3828
[page-events]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Page.swift#L108
[page-event]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Page.swift#L202
[ensure-browser]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L826-L842
[downloads]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Downloads.swift#L87-L105
[created]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/ApplicationDelegate.swift#L139-L151
[listen]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3830-L3874
[handle]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3939-L4028
[chromium-page]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift
[routed]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L4127-L4137
[policy]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L522-L533
[requests]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/PageRequests.swift#L22-L60
[drop-all]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3391-L3415
[insert]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L140-L147
[ensure]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3708-L3739
[ad-blocker]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/BlockListClient/AdBlocker.swift#L68-L89
[ad-cache]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/BlockListClient/AdBlocker.swift#L131
[live-folder]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/LiveFolders/GitHubLiveFolder.swift#L165-L243
[media]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/MediaLibrary.swift#L131-L139
[folder-watch]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/MediaLibrary.swift#L25-L40
[run-loop]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/ApplicationDelegate.swift#L153-L159
[calendar]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarUI/GoogleCalendar/GoogleCalendarAuthorization.swift#L21-L159
