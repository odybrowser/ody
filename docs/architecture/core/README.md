# Core

When Swift asks a page to go back, Chromium needs the navigation controller
for the right tab. When that tab changes, Swift needs to know which page to
refresh. Core connects those two directions inside the Chromium framework.

<a id="1-expose-native-application-context-and-page-interfaces"></a>

## Where a call crosses into C++

Follow the same operation through the live build.

| Layer | What happens on Back |
| --- | --- |
| [ChromiumPage][adapter] | The live [ODK](../odk/README.md) adapter sends `goBack` to its native page if one is present. |
| [ODYCore.h][header] and [ODYCore.mm][bridge] | The header exposes the Objective-C selector. Its Objective-C++ implementation checks the C++ handle and calls `GoBack()`. |
| [public/page.h][interface] | The C++ `ody::Page` interface defines the operation without importing Chromium headers. |
| [PageImpl][impl] | `GoBack()` checks `CanGoBack()` again before calling the current `WebContents` navigation controller. |

On the return path, a navigation state change calls
`PageImpl::NotifyStateChanged`. The observer forwards it through
`pageDidChangeState` to `ChromiumPage.stateChanged()`. Swift rereads
properties such as `canGoBack`. The command itself returns no destination.

The [Back guide](../../guides/go-back/README.md) also covers the case
where the UI handles Back without reaching Core.

<a id="2-keep-identity-ownership-and-view-attachment-separate"></a>

## What holds a live page?

`ChromiumPage` holds an `ODYPage`. That wrapper owns the C++ page through
a `std::unique_ptr<ody::Page>`. In contrast, Chromium’s tab strip holds the
inserted tab and its `WebContents`. [PageImpl][page-header] observes those
contents and keeps a weak reference to [WindowBrowser][window], the
connection to a Chromium browser for one window and profile.

This distinction matters in three places.

- **Move.** `PageImpl::MoveToWindow` detaches the existing tab and inserts
  it into the destination browser for the same profile. The tab keeps
  its history. [The caller checks the result](../../reference/page/README.md#pagemovetowindow)
  before changing the UI’s holder.
- **Replace.** When Chromium swaps in new contents,
  [WindowBrowser::OnTabStripModelChanged][strip] calls `Rebind`. The
  page disconnects the old observers, binds the replacement and reports
  a state change. A new observer needs a corresponding cleanup path in
  `Unbind` and a way to follow the replacement in `Bind`.
- **Remove.** The tab strip observer checks whether removal deletes the
  contents. This keeps a detach during a move from reporting a close.
  `NotifyClosed` removes the page from the open set before notifying its
  observer, so a second removal cannot send a duplicate close.

<a id="3-translate-commands-events-and-decisions-without-losing-their-lifetime"></a>

## Follow a dialog and its reply

A JavaScript prompt can outlive the call that opened it.

1. [Ody’s dialog integration][dialogs] identifies the page and passes
   the dialog and its reply to `PageImpl::RunDialog`.
2. The observer forwards the request. `ODYPageDialog` holds the native
   reply. `ChromiumPage` associates the Swift dialog with the native
   object and sends `PageEvent.dialog`.
3. The UI answers through [PageDialog][requests]. The bridge takes the
   stored reply before invoking it, so a second answer has no effect.
   If the engine dismisses the dialog first, the UI receives
   `.dialogDismissed` and removes the prompt without replying.

With no observer, `RunDialog` schedules a fallback. Alerts and unloads
proceed, while confirmations and prompts are declined. This fallback
belongs to dialogs. A permission request with no observer is dismissed.

## Where to change the integration

Keep native object interactions in [core/browser][browser]. Extend the
C++ interface and Objective-C bridge for operations the Swift adapter
needs. The [engine guide](../../guides/engine/README.md) covers changes
across layers. For a command that runs inside a document, follow the
[renderer example](../chromium/README.md#insert-a-stylesheet).

[adapter]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKLive/ChromiumPage.swift
[header]: https://github.com/odybrowser/ody/blob/main/core/objc/ODYCore.h
[bridge]: https://github.com/odybrowser/ody/blob/main/core/objc/ODYCore.mm
[interface]: https://github.com/odybrowser/ody/blob/main/core/public/page.h
[impl]: https://github.com/odybrowser/ody/blob/main/core/browser/page_impl.mm
[page-header]: https://github.com/odybrowser/ody/blob/main/core/browser/page_impl.h
[window]: https://github.com/odybrowser/ody/blob/main/core/browser/window_browser.h
[strip]: https://github.com/odybrowser/ody/blob/main/core/browser/window_browser.mm
[dialogs]: https://github.com/odybrowser/ody/blob/main/core/browser/ui/javascript_dialog_impl.cc
[requests]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/PageRequests.swift
[browser]: https://github.com/odybrowser/ody/tree/main/core/browser
