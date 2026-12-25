# Make your first change

Add a **Use Page Title** action to a tab’s context menu. It clears a custom
name and lets the existing title rules take over. This is a local exercise.
The action isn't part of the shipped menu.

You can complete it with the [stub build](../../learn/README.md). Before
editing, open a normal tab, note its label and use **Rename…** to give it a
custom name. Leave a second tab open so you can check which one changes.

## Find the operation before adding code

From the repository root, search the UI package.

```sh
git grep -n 'func renameTab' -- ui/Sources/Ody
```

The two matches do different jobs.

- [WindowModel.renameTab][model] takes the target tab ID and forwards an
  edit to the shared store.
- [SidebarState.renameTab][state] trims whitespace and turns an empty name
  into `nil` for `customTitle`. [SidebarTab.displayTitle][title] can then
  derive a label from the saved title or address.

That means you already have the state operation. You need one more way
to invoke it. Writing the current page title into `customTitle` would pin
that text even after the underlying title changes.

## Wire the command to its target

Open [TabContextMenu.swift][menu]. In `make()`, insert this after the
`Rename…` item, before the audio controls.

```swift
menu.addItem(
    MenuActionItem("Use Page Title", enabled: tab.customTitle != nil) { [model, tab] in
        model.renameTab(tab.id, to: "")
    })
```

The menu is built for the row under the pointer. That tab can differ from
the window’s selection. Use `tab.id` so the command changes the intended
record even if the row is in the background.

The [menu item initializer][item] accepts an explicit enabled state. The
single-tab path also serves Favorites. Multiple selected rows and live
folder entries have their own paths, which this exercise leaves alone.

## Check the result

Quit the development copy, rebuild with `scripts/run.sh --stub` and use
the same development data directory if you set one.

1. Right-click a tab without a custom title. The new action should be disabled.
2. Rename one tab, select the other and open the renamed tab’s context menu.
   Use **Use Page Title**. Only the renamed tab should revert.
3. Open another standard window on the same Space. Both should agree on the
   label while remaining free to select different tabs.
4. Quit normally and reopen the same development profile. The custom name
   should stay cleared. If it returns, follow the [save path](../../programming/persistence/README.md).

If the wrong row changes, check the ID at the menu boundary. If one window
lags behind, walk through [the store edit](../../programming/state/README.mdx).
Neither investigation requires changing Chromium.

## Prepare a contribution

Review `git diff`. A change of this scope should touch one menu file.
For a real contribution, explain the problem, what changed and what you
verified. Identify any live-engine behavior you have not exercised. See
[verification and pull requests](../verification/README.md).

[model]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/WindowModel.swift#L3268-L3270
[state]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarState.swift#L845-L852
[title]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/SidebarState.swift#L101-L132
[menu]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/ContextMenus/TabContextMenu.swift#L14-L54
[item]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/ui/Sources/Ody/App/SpaceMenu.swift#L105-L119
