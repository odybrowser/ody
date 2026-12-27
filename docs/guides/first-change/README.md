# Make your first change

Add a **Use Page Title** action to a tab’s context menu. It clears a custom
name and lets the existing title rules take over. This is a local exercise.
The action isn't part of the shipped menu.

You can complete it with the [stub build](../../learn/README.md). Before
editing, pin a single tab in a shared Space, note its label and use
**Rename…** to give it a custom name. Leave a second tab open so you can check which one changes.

## Find the operation before adding code

From the repository root, search the UI package.

```sh
git grep -n 'renameTab' -- ui/Sources
```

The matches do different jobs.

- [TabEdit.renameTab][state] is the edit. Its rule in `Apply.swift` trims
  whitespace and turns an empty name into `nil` for `customTitle`, so the
  row shows the page's own title again.
- [TabEditing.rename][model] takes the target content ID, finds its tab and
  commits that edit to the store that holds it.
- `SidebarCommand.renameTab` is how a row asks for it.

That means you already have the operation. You need one more way to
invoke it. Writing the current page title into `customTitle` would pin
that text even after the underlying title changes.

## Wire the command to its target

Open [StoreTabMenu.swift][menu]. In `make()`, insert this after the
`Rename…` item, before the audio controls.

```swift
let named = scope.records.tab(holding: content)?.customTitle != nil
menu.addItem(
    MenuActionItem("Use Page Title", enabled: named) { [scope, content] in
        scope.tabs.rename(content, to: "")
    })
```

The menu is built for the row under the pointer. That tab can differ from
the window’s selection. Use the menu's `content` so the command changes the
intended record even if the row is in the background.

The [menu item initializer][item] accepts an explicit enabled state. The
single-tab path also serves Favorites. Multiple selected rows and live
folder entries have their own paths, which this exercise leaves alone.

## Check the result

Quit the development copy, rebuild with `scripts/run.sh --stub` and use
the same development data directory if you set one.

1. Right-click a tab without a custom title. The new action should be disabled.
2. Rename one tab, select the other and open the renamed tab’s context menu.
   Use **Use Page Title**. Only the renamed tab should revert.
3. Open another standard window on the same Space. Both should show the
   pin’s original label. Rename the pin again, then clear its name while
   watching both windows. Each keeps its own selection. An ordinary tab
   would appear only in the window that owns its list.
4. Quit normally and reopen the same development profile. The custom name
   should stay cleared. If it returns, follow the [save path](../../programming/persistence/README.md).

If the wrong row changes, check the ID at the menu boundary. If one window
lags behind, walk through [the commit](../../programming/state/README.mdx).
Neither investigation requires changing Chromium.

## Prepare a contribution

Review `git diff`. A change of this scope should touch one menu file.
For a real contribution, explain the problem, what changed and what you
verified. Identify any live-engine behavior you have not exercised. See
[verification and pull requests](../verification/README.md).

[model]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Tabs/macOS/TabEditing.swift
[state]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyDomain/Edits/TabEdit.swift
[menu]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Sidebar/macOS/StoreTabMenu.swift
[item]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Controls/macOS/MenuActionItem.swift
