# Trace the Back command

Back can be available when the page has no previous address. To understand
why, start in the window that handles the command. You’ll follow the same
button through two different journeys.

## 1. Check what enables Back

Suppose a map links to a ferry timetable. Open the timetable in the same tab.
Then try opening it in a new ordinary tab with the map as its opener.

| How you arrived | What Back does |
| --- | --- |
| Same tab, with a previous entry | Returns to the map through the page’s history. |
| New ordinary tab with no history and an eligible opener | Requests a tab close and selects the opener if the close completes. |
| No history and no eligible opener | The window has no Back action. |

[NavigationController.canGoBack][window] checks both paths. The second asks
the window, through `NavigationHost.canReturnToOpener`, for an unpinned tab
outside a split whose opener is still available in the window’s sidebar,
possibly in another Space.

## 2. Follow the command

The order in [NavigationController.goBack][window] is important.

```swift
package func goBack(_ target: (any NavigationTarget)?) {
    guard let target else { return }
    if target.canGoBack { return target.perform(.back) }
    host?.returnToOpener(from: target.page)
}
```

When the page has its own history, the method returns immediately after
issuing the page command. Otherwise [the window][host] records which
content to return to and starts the normal close flow:

```swift
scope.selection.referrers[pair.content] = pair.opener
scope.closing.close(pair.content)
```

A page can [cancel a close](../../reference/page/README.md#closing-and-teardown).

## 3. Trace the engine path

Follow the first branch with a breakpoint at each step in a live build.

1. [ChromiumPage.goBack()][adapter] forwards the call to its native page if
   one is present.
2. [ODYPage][bridge] checks that its C++ page still exists.
3. [PageImpl::GoBack()][core] checks history again and calls Chromium’s
   navigation controller. The history may have changed since the UI read it.

The command returns no destination. On the way back,
[pageDidChangeState][delegate] triggers [stateChanged()][state], which
refreshes observable properties including `canGoBack`. Read
[`committedURL`](../../reference/page/README.md#navigation) to find out
which address actually committed.

## 4. Choose what to verify

In the [stub](../../learn/README.md), [StubPage.goBack()][stub] moves an
index through local history. Use it to check the UI’s choice between the
two branches. Use a separate live development profile to check redirects,
real navigation and a page that asks to stay open.

If Back unexpectedly closes the tab, inspect `page.canGoBack` and the
opener in `StoreNavigationHost` first. A breakpoint in Core alone will miss the
branch that chose to close.

[window]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Navigation/NavigationController.swift
[adapter]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L104
[bridge]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/objc/ODYCore.mm#L1152-L1156
[core]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.mm#L793-L797
[delegate]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L435
[state]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L191-L204
[stub]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKStub/StubPage.swift#L193-L201
[host]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Navigation/macOS/StoreNavigationHost.swift
