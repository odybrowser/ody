# Application, context and browser

A profile and a window answer different questions. **Which browsing data
should this page use?** Choose a context. **Where should an extension open
its tab?** Use the browser for that context and window.

The following calls run on the main actor. Here `engine` is the running
application, `profileID` identifies an existing profile and `windowID` is
the app’s UUID for an open window.

```swift
let context = engine.browserContext(id: profileID, type: .normal)
let browser = context.browser(windowID: windowID, type: .normal)
```

The first `.normal` selects regular browsing. The second selects a standard
window. Incognito browsing and popup windows are independent choices.

## BrowserApplication

[BrowserApplication.swift][app] defines the engine’s lifetime, profiles and
native window bindings.

```swift
func run(ready: @escaping @MainActor () -> Void) -> Int32
func browserContext(id: UUID, type: BrowserContextType) -> any BrowserContext
```

`run(ready:)` calls `ready` once after startup, before the event loop. Install
the app delegate there. The return value is the exit code when the run ends.

- **Choose a context.** Use `.normal` or `.incognito` with the profile UUID.
  Both share the profile’s preferences and extensions. Incognito downloads
  have a separate list that goes away with the incognito context.
- **Open a window.** Set `setRestoresLastSession(_:)` before opening the
  first window if the app should restore pages. The default is off. Call
  `attachWindow(_:id:)` once per native window.
- **Ask to close.** `await engine.askToLeave(windowIDs: ids)` checks unload
  handlers in window order and stops on the first refusal. Both outcomes
  leave the pages in place. On approval, call `closeWindow(id:)` as each
  window closes to end its remaining pages.
- **Take an approval back.** `cancelLeave(windowIDs:)` ends what an approved
  `askToLeave` began for windows that will stay open after all, as when a quit
  cannot save. Their pages are asked again by the next `askToLeave`.

A profile missing from `allProfiles()` is evidence of deletion only when
`listsEveryProfile` is true. The stub only knows profiles created through it.
See [Profiles](../../features/profiles/README.md).

## BrowserContext

[BrowserContext.swift][context] creates pages and provides [services](../services/README.md)
for the selected profile and browsing mode.

```swift
func makePage(windowID: UUID, restoring sessionID: PageSessionID?) async -> (page: any Page, restored: Bool)?
```

Pass `nil` for a new page or the session ID from a [closed page](../page/README.md#closing-and-teardown)
to try to recover its history during this run. Creation happens in the
background. Check the result before loading a saved address.

| Result | Caller action |
| --- | --- |
| `nil` | Creation failed. There is no page to install. |
| `(page, false)` | Install the page and load the intended URL. |
| `(page, true)` | Install the page with its restored history. Avoid loading the saved URL a second time. |

While the call is suspended, the tab may move or disappear. Ody
[looks up the current holder](../page/README.md#how-ody-handles-the-result)
again when the call returns.

## Browser

Keep the [Browser][browser] while its window uses this context. A window
that visits two profiles may hold two browsers. Each exposes observable
`extensionActions` for its selected page and at most one `extensionPopup`.

```swift
func browser(windowID: UUID, type: BrowserType, claiming created: CreatedBrowser.ID?) -> any Browser
```

This factory belongs to `BrowserContext`. Use the two-argument overload for
an ordinary request. Use `.popup` for a Little Ody window. Popup browsers
do not participate in session restoration.

When the engine creates a browser itself, `BrowserApplication.createdBrowsers`
delivers a `CreatedBrowser`. Choose the context using its `profileID` and
`contextType`, then pass its `id` to `claiming:` when obtaining the browser
for the receiving window. The browser reports its pages through `.opened`.

## BrowserEvent

Read `browser.events` as an `AsyncStream<BrowserEvent>`. Each event brings
live pages. Install or drop each one.

```swift
case opened(any Page, isActive: Bool)
case restoredPages([RestoredPage])
```

**`.opened`** delivers an individual page, for example one created by an
extension. `isActive` indicates whether the engine opened it in the foreground.

**`.restoredPages`** delivers one batch when the browser finishes waiting
for the previous launch’s session. An empty array also signals completion.
Ody looks up each entry’s `lastSessionID` among the session links stored
for that window and context, then drops any page whose content is missing
or already has a live page. The
[stub][stub] sends an empty batch.

Read [how a window receives the batch][receiver] or continue to [Page](../page/README.md).

[app]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/BrowserApplication.swift
[context]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/BrowserContext.swift
[browser]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Browser.swift
[stub]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKStub/StubExtensions.swift#L99-L107
[receiver]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/macOS/RestoredPages.swift
