# Start here

Open a map, follow a link to a ferry timetable, then press Back. The sidebar,
the navigation history and the pixels in the window all change. Which part of
Ody would you edit to change the behavior of that button?

In these chapters you’ll run the Mac app, follow a page between windows and
trace Back from Swift into Chromium. You can read the walkthroughs without
building anything.

## Run the app without building Chromium

On an Apple silicon Mac with Xcode 27 or newer installed in
`/Applications/Xcode.app`, run these commands in Terminal. If you already
have the repository, run just the last command from its root.

```sh
git clone https://github.com/odybrowser/ody.git
cd ody
scripts/run.sh --stub
```

The stub opens the native app with placeholder pages. Try creating a Space,
opening a tab and pinning it. You can work on the sidebar, window layout and
selection this way. Loading an actual interactive map requires the
[live build](https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#build-and-run).
The stub and live development apps have separate default profiles.

## Follow a change through Ody

**Create a Space in an existing profile.** Give it a name and a color.
`WindowModel` asks `SidebarState` to add the Space and its sidebar roots.
You can work on this operation entirely in the [UI package][ui].

**Navigate a page with history.** Press Back. The window asks a Swift
`Page` to go back. The same call can move through a list of placeholder
addresses in the stub or reach the navigation controller in Chromium.

| Where to look | What happens there |
| --- | --- |
| [UI][ui] | Chooses the page and decides whether Back should act on it. |
| [ODK](../architecture/odk/README.md) | Defines the Swift interface that both engines implement. |
| [Core](../architecture/core/README.md) | Connects the live adapter to Chromium’s native objects. |
| [Chromium](../architecture/chromium/README.md) | Owns the page’s navigation history and renders its document. |

The two paths meet in the UI. A tab can exist in the sidebar before the app
has made a page for it. That distinction matters as soon as a second window
selects the same tab.

## Read next

1. [Two windows, one live page](page-ownership/README.mdx) — see which
   window holds the map and predict where its next dialog will appear.
2. [Trace the Back command](../guides/go-back/README.md) — follow a real
   call and find the case where the window closes a tab instead.
3. [Explore the ODK reference](../reference/README.md) — choose the right
   object for a change and look up what its caller can rely on.

[ui]: https://github.com/odybrowser/ody/tree/main/ui/Sources/Ody
