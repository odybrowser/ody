# Developer tools

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Developer mode shows a toolbar over the page with Arc's tools, and DevTools
open docked beside the page or in a window of their own.

## Where it lives

- `Features/Developer/` holds `DeveloperCommand` and `DeveloperController`.
- `Features/Developer/macOS/` holds the toolbar, `DevToolsWindowController`,
  which follows its page for the page's life, and the docked view.
- Tools close with their page and when a Little window's page moves to a
  regular window.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Developer views and native code

From `SharedWindowsFeature/DevToolsState.swift`, now `Features/Developer/macOS/DevToolsState.swift`.

- **`DevToolsState`**: As Arc's `SharedWindowsFeature.DevToolsState`: shared by every window and kept in memory only, one docked size per side, as DevTools' share of the page's split.
- **`DevToolsState.defaultDimension`**: As measured in Arc: a third of the split, splitter included, on each side until resized.

From `DevToolsView.swift`, now `Features/Developer/macOS/DevToolsView.swift`.

- **`WebContentSplitView`**: As Arc's `WebContentViewControllerSplitView`: a page and its docked DevTools side by side, with AppKit's 10 pt pane splitter between them. The page stays the same view whatever the side, so docking never moves it out of its window.
- **`WebContentSplitView.body`**, at `.onChange(of: devTools.display == nil) { _, closed in`: As Arc: opening DevTools gives it the keyboard and closing gives it back to the page.
- **`WebContentSplitView.devToolsLength`**: As Arc's split view: either side can be dragged down to nothing.
- **`PaneSplitterDivider`**: Draws the divider as Arc's `NSSplitView` does, in its `.paneSplitter` style.

From `DevToolsWindowController.swift`, now `Features/Developer/macOS/DevToolsWindowController.swift`.

- **`DevToolsWindowController`**: As Arc's `DevToolsWindowController`: a page's undocked DevTools, in a "Developer Tools" window of its own.
- **`DevToolsWindowController.windows`**: As Arc's `DevToolsManager.devToolsWindows`: one window per page.
- **`DevToolsWindowController.frameName`**: Arc's name; its own key reads `Optional(…)` around the bundle ID, a slip Ody doesn't copy.
- **`DevToolsWindowController.follow`**: Shows and closes the page's window as its DevTools' display changes, for the page's life. A Little window's page has them undocked because the engine doesn't dock a popup browser's, as ArcCore's.
- **`DevToolsWindowController.window`**: As Arc's: a 1 × 1 window, as its hosting view makes it, centred unless a frame was saved, then grown to 512 × 544 from its top left, so a first window opens a little right of the screen's middle.
- **`DevToolsWindowController.performWindowCommand`**: As Arc's: ⌥⌘I and F12 close the window they're pressed in. The tools window answers the menu's one command action for the Developer Tools items alone and turns the other commands down.
- **`FollowedPage`**: Read back on the main actor only.

From `DeveloperToolbar.swift`, now `Features/Developer/macOS/DeveloperToolbar.swift`.

- **`DeveloperToolbar.fill`**: Calibrated against Arc's orange dark toolbar and its default light toolbar.

Return to the [feature inventory](../README.md).
