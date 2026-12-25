# Windows, selection and live pages

A window can select a tab, display several panes and direct a toolbar
command to a temporary page. Those responsibilities have separate
lookups in [WindowModel][window].

## Select a record

`selectedSpaceID` identifies the current Space. `selectedTabIDs` remembers
a selection per Space in this window. The computed `selectedTabID` can be
`nil`, including while the Space creation form is open.

For a normal tab, the sidebar row and the selected tab share an ID. In
the current split model, [selectedRowID][row] resolves the parent split
while `selectedTabID` identifies the focused tab inside it.

## Resolve the presentation

Imagine a split containing A on the left and B on the right. Both pages
are loaded here and B is focused. The window’s lookups return the following.

| Read | Result | Use it for |
| --- | --- | --- |
| `selectedRowID` | The split’s ID | Highlighting the sidebar row |
| `selectedTabID` | B | Acting on the focused tab |
| `presentedTabIDs` | A, B | Laying out panes in tree order |
| `presentedPages` | Page B, page A | Visiting held pages with the focused one first |
| `frontPage` | Page B, unless a Peek is in front | Routing toolbar commands |

The [pane list][panes] describes the layout. The page list omits missing
pages and changes order with focus. Never zip the two arrays to attach
views. Resolve each pane’s page by its tab ID.

Pane focus and keyboard focus also differ. Moving the keyboard into the
address field need not change the selected tab. Use [Page.hasFocus][page]
when the question is whether the page has keyboard focus.

## Hold a page

A window can retain pages for background tabs. It can also select a tab
whose page is held elsewhere. Selection alone tells you neither whether
the engine object exists nor who should receive its next event.

- **Creating.** A creation token lets the app find the current owner after
  awaiting [makePage](../../reference/browser/README.md#browsercontext).
- **Showing.** ODK supplies a native view. Detaching it hides the page
  from the engine while the page can keep its history.
- **Moving.** Check [Page.move(toWindow:)](../../reference/page/README.md#pagemovetowindow)
  before releasing the old holder. A move can fail.
- **Ending.** A user close can be cancelled. A discarded page ends its
  event stream. [Closing and teardown](../../reference/page/README.md#closing-and-teardown)
  explains when each operation is appropriate.

Work through [the interactive handoff](../../learn/page-ownership/README.mdx)
to see which window receives the next dialog. In the redesign, a
[tab embeds its content](../../decisions/tab-composition/README.mdx) and the
[controller design](../../decisions/ui-architecture/README.mdx) separates
the live page from the window that presents it.

[window]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L409-L428
[row]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L2111
[panes]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/BaseModels/SidebarSplitViewData.swift#L123-L136
[page]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Page.swift
