# Add an ODK capability

Use the [ODK folder map](../../architecture/odk/README.mdx#odk-folder-map)
and [Core folder map](../../architecture/core/README.mdx#find-the-implementation)
to locate the files in this guide.

Start with the smallest operation the app needs from the engine. Identify
the receiver, what the caller gets back and what happens if the receiver
disappears. Choose the [ODK protocol](../../reference/README.md) that owns
that lifetime.

Consider a concrete change. Copying a sidebar record preserves a URL, but
the new page also needs the source’s Back and Forward history. Ody already
implements this with `Page.duplicate()`. Use its implementation as a pattern
for adding a page operation.

## 1. Define what crosses the boundary

The app owns tab placement, names and selection. The engine owns navigation
history. A request for a second page with independent history belongs on
[Page][page], even when the user initiates it from a sidebar row.

```swift
func duplicate() -> (any Page)?
```

This is a synchronous requirement on a main-actor protocol. A successful
call returns a new page in the same window, hidden and already starting
to load its current entry. The caller can install it immediately. The
return value says nothing about whether that load will finish successfully.
A missing result means the caller needs a fallback.

For a new operation, decide whether a missing value is enough. If the UI
needs to distinguish a timeout from an unsupported operation, give it a
typed result, as [StyleSheetResult][stylesheet] does.

## 2. Implement the stub

Add the requirement to [StubPage][stub]. Model the state that the caller
can observe. Here a copy needs a fresh page ID and its own history position.

```swift
guard history.indices.contains(historyIndex) else { return nil }
let page = StubPage(id: UUID(), windowID: windowID, context: context)
page.history = history
page.historyIndex = historyIndex
page.show(history[historyIndex])
return page
```

Calling `load(_:)` on the copy would [append another entry][load] and
discard its forward history. Calling `show` displays the entry already
present at the copied position.

## 3. Connect the live adapter to Core

Work from the native operation back toward Swift. Keep Chromium types
inside [Core](../../architecture/core/README.mdx).

| Change | What the existing operation does |
| --- | --- |
| Declare the C++ contract in [core/public/page.h][public] and the [override][override] | `Clone()` returns a `std::unique_ptr<Page>`. Ownership travels with the result. |
| Implement it in [PageImpl][impl] | Clone the source `WebContents`, [wrap and insert it][wrap] in the source browser, then call `LoadIfNecessary()`. A missing source, lost browser or failed insertion can yield a null result. |
| Expose it in [ODYCore.h][header] and [ODYCore.mm][bridge] | `clonePage` moves the C++ result into a new `ODYPage`. A missing native page or clone yields `nil`. |
| Implement the Swift requirement in [ChromiumPage][live] | Swift imports the method as `clone()`. Wrap its result with a fresh ID and delegate. |

```swift
func duplicate() -> (any Page)? {
    page?.clone().map { ChromiumPage(id: UUID(), page: $0, delegate: PageDelegate()) }
}
```

The native operation uses Chromium’s existing clone API. This change fits
entirely in Ody. If your change needs a new Chromium hook or exported
class, follow [Extend Core or patch Chromium](../chromium/README.md).

## 4. Make the caller own the fallback

The [menu action][menu] passes a content ID to [TabPageActions.duplicate][caller].
It looks up the window that holds the page and gives the page's address and
title to [TabDuplication][copy], which commits an [`insertTab`][record] edit
for the copy. Only after the record exists does it try to duplicate the
page.

```swift
guard let copy = copies.copy(content, at: page?.url, titled: page?.title) else { return }
guard let holder, let clone = page?.duplicate() else {
    pages.ensure(copy)
    return
}
holder.install(clone, for: copy)
```

If the tab has no live page, or cloning fails, the app still has a valid
record. It requests a page for that record without promising copied
history. On success the source holder installs the clone, even when the
command came from a different window. The new page needs its own event
consumer. [Moving an existing page](../../learn/page-ownership/README.mdx)
keeps its existing consumer.

## 5. Verify the contract

In a disposable build, navigate one tab through three addresses A, B and C.
Go back to B and duplicate the tab. Open the copy and go forward to C.
The original should still be at B and able to go back to A. Checking only
the initial URL would miss a broken history copy.

Use the stub for the state transitions and the live build for Chromium’s
history and loading behavior. Check the fallback separately with a saved
tab that has no live page. Use the [verification guide](../verification/README.md) to record which
paths you exercised.

[page]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Page.swift#L146-L148
[stylesheet]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Page.swift#L28-L30
[stub]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKStub/StubPage.swift#L590-L597
[load]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKStub/StubPage.swift#L186-L191
[public]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/public/page.h#L528-L530
[override]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.h#L168
[impl]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.mm#L958-L967
[wrap]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/browser/page_impl.mm#L373-L384
[header]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/objc/ODYCore.h#L407
[bridge]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/core/objc/ODYCore.mm#L1356-L1364
[live]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumPage.swift#L134-L136
[menu]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Sidebar/macOS/StoreTabMenu.swift
[caller]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/macOS/TabPageActions.swift
[copy]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/TabDuplication.swift
[record]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Edits/TabEdit.swift
