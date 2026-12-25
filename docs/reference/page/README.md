# Page

A `Page` represents one live web page and its navigation history. Use it to
load a URL, show the page in a window, or [move it to another window](#pagemovetowindow)
without reloading. A sidebar tab can outlive its page.

```swift
@MainActor
public protocol Page: AnyObject, Observable
```

Read state and issue commands on the main actor. Views that read observable
properties update as those properties change. See [Page.swift][protocol] for
the full set of members.

## Creation and identity

[Compare the creation paths](../../architecture/odk/README.mdx#from-a-tab-to-a-page)
for a fresh page, a restored page, a stub and a tab closed during creation.

[BrowserContext.makePage(windowID:restoring:)][creation] creates a page in the
background. It returns `nil` if creation fails. On success, check `restored`
before loading the tab’s saved URL. If the engine restored the history, issuing
another `load(_:)` would start a new navigation.

| Member | What it identifies |
| --- | --- |
| `id: UUID` | This page for its lifetime. The sidebar tab has its own ID. |
| `profileID: UUID` | The profile of the browser context that created the page. |
| `tabSessionID: Int32` | The engine’s tab for session restoration. |

Attach `view` only while showing the page. Detaching the view hides the page
from the engine. It can keep its history and continue to receive events.

## Navigation

`load(_:)` requests a navigation. Returning from the call tells you neither
which URL committed nor whether the document loaded.

| Question | Read |
| --- | --- |
| Which address should I display? | `url`, the engine’s visible URL. |
| Which address committed? | `committedURL`. This excludes intermediate redirects. |
| Is the page loading? | `isLoading` and `loadProgress`. |
| How did the navigation end? | `navigationResult` is `nil` while pending, then `.loaded` or `.failed`. |
| Can I navigate through history? | Check `canGoBack` or `canGoForward` before calling `goBack()` or `goForward()`. |

## Page.move(toWindow:)

Place the same page in the app window identified by `windowID`. The call
returns synchronously on the main actor.

```swift
@discardableResult
func move(toWindow windowID: UUID) -> Bool
```

- **`true`** — The page is at the destination. Its identity, profile, engine
  tab and navigation history stay intact. Asking for the current window also
  succeeds for a live page already there.
- **`false`** — The destination did not acquire the page. If the engine
  refused the move, the old window still holds it. The live adapter also
  returns `false` when the underlying page is gone.

### How Ody handles the result

When adopting an existing page, [WindowModel][adoption] checks the result
before releasing the page from its previous holder. Here `id` belongs to
the receiving window.

```swift
guard page.move(toWindow: id) else { return false }
holder.release(tabID)
```

After a successful move, Ody tries to move any attached Peek separately.
If that second call fails, the Peek stays with the old holder and Ody still
installs the primary page in the receiving window.

If the intended window changes [while the page is being created][late],
Ody tries to move the new page when it arrives. On failure, Ody drops the
unclaimed page.

### Live and stub behavior

[ChromiumPage][live] calls [Core through ODYPage][bridge].
[Core][core] moves Chromium’s existing tab between browsers. It can fail
if the source is gone, the destination browser is unavailable or the tab
cannot be detached. [StubPage][stub] always returns `true`, so a stub run
cannot exercise refusal.

Follow the handoff in [Two windows, one live page](../../learn/page-ownership/README.mdx).

## Events and decisions

The engine waits for `navigationPolicy` to return a decision. The live
adapter [defaults to `.navigate`][policy] when no callback is installed.

By contrast, `events` delivers an `AsyncStream<PageEvent>`. Ody keeps
[one consumer per page][consumer] and looks up the current holder when
routing a dialog. Moving a page leaves that consumer in place.

- `.dialog` asks the app to present a [PageDialog][dialog] and answer once
  with `accept` or `cancel`.
- `.dialogDismissed` means the engine withdrew the dialog. Dismiss its UI
  without sending a reply.

## Closing and teardown

Use `close()` for a user request. Unload handlers can keep the page open.
Wait for `.closeCancelled` or `.closed` before deciding whether to remove it.
The engine can also send `.closed` on its own, optionally supplying a
`PageSessionID` for restoration until the app quits.

Use `drop()` to discard a page the app no longer needs. It ends the event
stream without requesting a user close. Do not wait for `.closed` after a
drop.

[protocol]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Page.swift
[creation]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/BrowserContext.swift#L9-L11
[adoption]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3769-L3784
[late]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3724-L3736
[live]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L131-L132
[bridge]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/objc/ODYCore.mm#L1252-L1254
[core]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.mm#L969-L996
[stub]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKStub/StubPage.swift#L300-L308
[policy]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L522-L533
[consumer]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3830-L3861
[dialog]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/PageRequests.swift#L22-L60
