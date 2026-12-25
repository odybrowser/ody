# Chromium

A live Ody window contains a native sidebar and toolbar around a Chromium
page. Chromium manages the browser session, network requests, page history
and rendering. The [UI](../ui/README.mdx) decides where the page appears.
[Core](../core/README.mdx) connects the two inside Chromium’s framework.

<a id="1-keep-chromiums-browser-infrastructure-behind-a-native-interface"></a>

## Find the right process

| Work | Where to start |
| --- | --- |
| Choose a profile, retrieve history or change a site setting | Browser process. [Profile services][profiles] resolve the profile, and browser services operate on its data. |
| Navigate, move a tab or observe a page | Browser process. [PageImpl][page] follows the tab’s `WebContents`, which coordinates its frames and navigation. |
| Change a specific document’s style | Renderer process. [PageOperations][renderer] works on the target frame’s current document. |

A page can contain frames running in different renderer processes.
Addressing an operation to the page alone cannot identify which document
should receive it.

<a id="2-expose-engine-capabilities-through-core"></a>

## What belongs in a patch?

[The build script][build] links this repository’s `core/` into the pinned
Chromium checkout as `src/ody`. Its [GN target][gn] builds the browser,
renderer and bridge code. The [patch series][patches] connects that code
to Chromium, including the framework link and the renderer client.

When an existing Chromium interface exposes what you need, implement
the integration under `core/`. If the change requires a new hook inside
Chromium, follow the [patch workflow][contributing]. The Ody repository
tracks the exported patch. The full Chromium source stays in the local
checkout.

For example, [ad blocking](../../features/ad-blocker/README.md) has several
owners. Ody chooses and downloads lists. Its [browser service][blocker]
applies the configuration, while the [renderer client][renderer] handles
cosmetic rules in documents. Changing which lists appear in Settings
belongs in the app.

<a id="3-connect-browser-side-commands-to-renderer-processes"></a>

## Insert a stylesheet

Suppose a contributor wants to outline links in the first available
frame. The [Page interface][swift] exposes the frame IDs and the result
of insertion.

```swift
guard let frame = page.frameIDs.first else { return }
let result = await page.insertStyleSheet("a { outline: 1px solid blue }", in: frame)
```

Select **Stylesheet** in the [Core data flow diagram](../core/README.mdx#where-a-call-crosses-into-c)
to follow the request and reply.

That frame can navigate while the operation is in flight. The document
identity has to survive two checks.

1. **Browser process.** [PageImpl::InsertStyleSheet][request] resolves
   the frame token against live frames belonging to the current page.
   A request holds a weak document reference, observes the target
   process and starts a five-second timer.
2. **Process boundary.** The [PageOperations Mojo interface][mojo]
   carries the document token and CSS to the target renderer. Mojo
   is Chromium’s interprocess messaging system.
3. **Renderer process.** The receiver checks the token against the
   frame’s current document before inserting an author stylesheet.
   It replies with a Boolean. The browser checks that the document
   still belongs to the page before reporting success.

### Interpret the result

| Swift result | What the caller knows |
| --- | --- |
| `.inserted` | The renderer acknowledged insertion and the document still matched when the browser handled the reply. Each call adds a separate sheet. |
| `.frameGone` | The original target is unavailable or no longer matches. Resolve the frame again before targeting a new document. |
| `.rendererCrashed` | The target renderer exited abnormally. This can affect a child frame. |
| `.disconnected` or `.timedOut` | Insertion is unconfirmed. At the deadline, a closed pipe gives the former and an open pipe the latter if the document is still valid. A blind retry could add a second sheet. |
| `.unsupported` | The [stub][stub] reports no live frames and returns this result for insertion. The example above exits at the guard on the stub. |

[Extend Core or patch Chromium](../../guides/chromium/README.md) walks
through the two checkouts and the patch workflow. To expose an operation
in both adapters, see [Add an ODK capability](../../guides/engine/README.md).

[profiles]: https://github.com/odybrowser/ody/blob/main/core/browser/profile_services.cc
[page]: https://github.com/odybrowser/ody/blob/main/core/browser/page_impl.mm
[renderer]: https://github.com/odybrowser/ody/blob/main/core/renderer/content_renderer_client.cc
[build]: https://github.com/odybrowser/ody/blob/main/scripts/build.sh
[gn]: https://github.com/odybrowser/ody/blob/main/core/BUILD.gn
[patches]: https://github.com/odybrowser/ody/tree/main/chromium/patches
[contributing]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#change-chromium
[blocker]: https://github.com/odybrowser/ody/blob/main/core/browser/ad_blocker_service.cc
[swift]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Page.swift
[request]: https://github.com/odybrowser/ody/blob/main/core/browser/page_operations.cc
[mojo]: https://github.com/odybrowser/ody/blob/main/core/common/page_operations.mojom
[stub]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKStub/StubPage.swift
