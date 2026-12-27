# Windows, selection and live pages

A window can select a tab, display several panes and direct a toolbar
command to a temporary page. Those responsibilities have separate
lookups in a window's [WindowScope][window].

## Select a record

`selection.shownSpace` identifies the current Space. `selection.chosen`
remembers a content per Space in this window. The computed
`selection.current` can be `nil`, including while the Space creation form
is open.

The selection names a content. For a plain tab that is its one content. In
a split it is the focused pane, and the [sidebar row][row] is the tab that
holds it.

## Resolve the presentation

Imagine a split containing A on the left and B on the right. Both pages
are loaded here and B is focused. The window’s lookups return the following.

| Read | Result | Use it for |
| --- | --- | --- |
| `records.tab(holding: selection.current)` | The split | Highlighting the sidebar row |
| `selection.current` | B | Acting on the focused content |
| `selection.presented` | A, B | Laying out panes in the tab's order |
| `pages.presented` | Page B, page A | Visiting held pages with the focused one first |
| `front.page` | Page B, unless a Peek is in front | Routing toolbar commands |

The [pane list][panes] describes the layout. The page list omits missing
pages and changes order with focus. Never zip the two arrays to attach
views. Resolve each pane’s page by its content.

Pane focus and keyboard focus also differ. Moving the keyboard into the
address field need not change the selected tab. Use [Page.hasFocus][page]
when the question is whether the page has keyboard focus.

## Hold a page

A window can retain pages for background tabs. It can also select a tab
whose page is held elsewhere. Selection alone tells you neither whether
the engine object exists nor who should receive its next event.

- **Creating.** A reservation with a generation lets the coordinator find
  the current holder after awaiting [makePage](../../reference/browser/README.md#browsercontext).
- **Showing.** ODK supplies a native view. Detaching it hides the page
  from the engine while the page can keep its history.
- **Moving.** Check [Page.move(toWindow:)](../../reference/page/README.md#pagemovetowindow)
  before releasing the old holder. A move can fail.
- **Ending.** A user close can be cancelled. `drop()` ends the page’s event
  stream. A [renderer discard](../../reference/page/README.md#freeze-and-discard)
  keeps the page and subscription alive. [Closing and teardown](../../reference/page/README.md#closing-and-teardown)
  explains when each operation is appropriate.

Work through [the interactive handoff](../../learn/page-ownership/README.mdx)
to see which window receives the next dialog. The
[tab composition decision](../../decisions/tab-composition/README.mdx) explains
why a tab embeds its content, and the
[controller design](../../decisions/ui-architecture/README.mdx) why the
live page is separate from the window that presents it.

[window]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Windows/macOS/WindowScope.swift
[row]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Sidebar/macOS/SidebarRowFacts.swift
[panes]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Presentation/WindowPresentation.swift
[page]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Page.swift
