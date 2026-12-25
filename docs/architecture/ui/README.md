# UI

Open two standard windows on the same Space. Create another Space in the
first window. Both sidebars can show the new Space, but only the first
window switches to it. The shared edit and the local selection have
different owners.

<a id="1-own-shared-product-data-and-each-windows-decisions"></a>

## Where state lives

| Scope | Owner | What to look for |
| --- | --- | --- |
| Application | [ApplicationDelegate][app] | Shared services, window controllers, [startup and quit](../startup/README.md). |
| Shared sidebar | [SidebarStore][store] and [SidebarState][state] | Profiles, Spaces, the item tree and Archive. The store coordinates edits and persistence. |
| Window | [WindowModel][model] | Selected Space, selection per Space, live pages by tab ID and pending page creation. |
| Native presentation | [BrowserWindowController][controller] and [WindowLayoutController][layout] | AppKit window lifetime, input, sidebar layout and hosting SwiftUI content. |
| Web page | [ODK Page](../../reference/page/README.md) | Navigation history, document state, native view and page events. |

### Follow Create Space

1. [SpaceCreationState][draft] keeps the draft in memory. Its `canCreate`
   check requires a title with a non-whitespace character.
2. `WindowModel.completeSpaceCreation` resolves the profile and calls
   `SidebarState.addSpace` inside `store.edit`. The store asks its windows
   to reconcile their selections and pages, then schedules a save.
3. The initiating window calls `selectSpace` if asked to select the result.
   The shared edit by itself does not select a Space in every window.

Change the title rule in the draft, the insertion rule in the shared model
and the selection behavior in the window. See [working with state](../../programming/state/README.mdx)
for the programming pattern, then [add a SwiftUI control](../../guides/ui/README.md)
to the draft.

<a id="2-compose-native-presentation-and-manage-page-hosts"></a>

## From a selected tab to a visible page

`WindowModel.select` asks the sidebar which tabs to present. In a
[split](../../features/split-view/README.md), a single selection can
reveal several tabs. For each one, `ensurePage` checks what already exists.

| What the window finds | What it does |
| --- | --- |
| Its own page or pending creation | Reuses the work already in progress. |
| A page held by another window | Asks ODK to [move the page](../../reference/page/README.md#pagemovetowindow) before changing the holder. |
| Creation pending in another window | Takes the creation token and any pending URL. |
| No page or pending creation | Asks the tab’s browser context to create a page. |

A window asking for close approval skips taking a page or pending creation
from another window.

After the asynchronous call, the window still holding the token receives
the result. A missing tab or owner makes the page unusable, so Ody drops
it. If ownership changed, Ody checks the move result before installation.

[PageHostView][host] puts the page’s `NSView` in a SwiftUI layout. A layout
transition can move that view between containers, even within the same
window. The host checks where the view is before handing it back to an
earlier container. That protects a view a newer host has already taken.

The [platform proposal](../../decisions/platforms/README.mdx) follows the
command bar from shared behavior to native controls and shows which
responsibilities could move out of `WindowModel`.

<a id="3-coordinate-engine-decisions-saved-state-and-feature-services"></a>

## How changes come back

Suppose a background tab finishes loading after you select a different
one. Which sidebar row should get the title?

`WindowModel.observe` tracks the tab ID and the page object. Before saving
a change, it checks that the same object still occupies that tab’s entry.
The window waits for a successful load and a nonempty title. This keeps
a late update from an old page out of a replacement page’s row.

A dialog takes a different path. `listen(to:)` reads one event stream for
the life of a page. It looks up the current holder by page ID when routing
the dialog, so a handoff does not require another consumer. Follow
[one page between two windows](../../learn/page-ownership/README.mdx)
to see both outcomes.

## Current implementation

Each split pane has its own tab today. The [tab composition proposal](../../decisions/tab-composition/README.mdx)
explores one tab with several destinations. Use the [current primitives](../../primitives/README.md)
when tracing the code.

### State and persistence

- <a id="sidebar-state"></a>[Sidebar state](../../features/sidebar/README.md) covers the tree, window selection, Archive and page recovery.
- <a id="favorites"></a>[Favorites](../../features/favorites/README.md) covers profile scope and placement.
- <a id="files"></a>[Saved state and recovery](../../features/saved-state/README.md) covers file formats, backups and Restore Data.

### Presentation and input

- <a id="sidebar-motion"></a>[Sidebar motion](../../features/sidebar-motion/README.md) covers the pager, resizing, the floating sidebar and Space gestures.
- <a id="peek"></a>[Peek](../../features/peek/README.md) follows a preview from link routing to dismissal.
- <a id="command-bar"></a>[Command bar and history](../../features/command-bar/README.md) explains ranking and Return modifiers.
- <a id="key-bindings"></a>[Shortcuts](../../features/key-bindings/README.md) explains how a window and its page share keyboard input.
- <a id="tab-switcher"></a>[Recent-tab switcher](../../features/tab-switcher/README.md) covers the window’s recent tabs and keyboard selection.

### Engine services

- <a id="downloads"></a>[Downloads](../../features/downloads/README.md) covers the Library, flyout and quit confirmation.
- <a id="context-menu"></a>[Page context menu](../../features/context-menu/README.md) follows an engine command into the app.
- <a id="extensions"></a>[Extensions](../../features/extensions/README.md) covers consent, popups and extension-created pages.
- <a id="picture-in-picture"></a>[Picture-in-picture](../../features/picture-in-picture/README.md) explains floating video and sidebar controls.

See the [feature inventory](../../features/README.md) for coverage and verification limits.

[app]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/ApplicationDelegate.swift
[store]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SidebarStore.swift
[state]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SidebarState.swift
[model]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/WindowModel.swift
[controller]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/BrowserWindowController.swift
[layout]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/App/WindowLayoutController.swift
[draft]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/SpaceCreation/SpaceCreationState.swift
[host]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/BrowserWindowView.swift
