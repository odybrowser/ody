# Feature owners

Briefs 25–38 of the [migration plan](../../decisions/migration/features/README.md)
gave every feature that runs on a normal launch an owner under
`ui/Sources/Ody/Features/`. The goal was to keep Arc's look and interactions
while changing who holds each feature's state and who may change it. Some
behavior did change, listed under [Behavior that changed](#behavior-that-changed).
No check sent a real key or pointer event, so the interactions are covered
only as far as [Limits](#limits) says.

A feature reaches the tabs, Spaces and windows only through a host protocol.
Since brief 40 a store-backed host answers it, a `Store…` file in the
feature's `macOS/` folder, over the window's
[`WindowScope`](../store-shell/README.md). Brief 41 removed the adapters in
`LegacyBoundary/` that answered from `WindowModel`, `SidebarStore` and
`SidebarState`, with those owners.

The decision lists in the feature notes were taken from the source as it
stood in briefs 25–38. An entry that names a member of `WindowModel`,
`SidebarStore` or `SidebarState`, or quotes a line that read `model.`, keeps
that wording. The rule it records is kept by the owner in the table below.

## Where it lives

A feature folder holds the rules that need no Mac: commands, state, policies
and message values, built into `OdyApplication`. Its `macOS/` folder holds
the views, windows, AppKit interaction, system clients and the feature's
store-backed host.

Two scopes hold the owners.

- **`ApplicationFeatures`** in `Features/Application/macOS/` has one of each
  per launch: waiting navigations, page requests, profiles, import, Live
  Folder refreshes, account previews, picture-in-picture, the capture
  library, software updates and the Peek link preferences.
- **`WindowFeatures`** in `Features/Windows/macOS/` has one of each per
  window: undo, layout actions, commands, the Space editor, the command bar,
  navigation, find, site settings, the switcher, Peek, Little Ody, the
  permission prompt, save prompts, toasts, focus, extensions, developer
  tools, sidebar previews and capture. It also carries the application's
  owners a window's views use.

A leaf view takes the owner it uses. A composite surface, such as a toolbar,
Peek, the Little window or a sidebar page, takes the window's
`WindowFeatures`. A fact no controller owns yet comes from a small host
protocol: `PageChrome` for the front page and its address, `SplitPaneActions`
for pane actions, `SpacePagesHost` for the shown Space and its cards, and
`LittleWindowHost` for a Little window's profile and downloads.

## Owners

| Feature | Owner | Scope | Rules that need no Mac |
| --- | --- | --- | --- |
| Space editor and themes | `SpaceEditorController`, `SpaceCommands` | Window | `SpaceCreation`, `SpaceStyleEditor`, `ThemeColorConversion`, the theme's coding in `OdyDomain` |
| Command bar | `CommandBarController` | Window | Ranking, text matching, the empty bar's order, picks |
| Commands, shortcuts and undo | `WindowCommands`, `CommandGate` | Window | `WindowCommand` and each feature's command enum, `WindowSituation` |
| Recent-tab switcher | `SwitcherController` | Window | `RecentSwitcher` |
| Peek | `PeekController` | Window | Anchorage, dismissal, expansion |
| Little Ody | `LittleController`, `LittleWindowPresenter` | Window | Entry points, opening, reuse, restoring, archiving, frames |
| Navigation, find and site controls | `NavigationController`, `FindController`, `SiteSettingsController` | Window | `WaitingNavigations`, `NavigationTarget`, `FindSession`, `ZoomState` |
| Dialogs and permissions | `PageRequestCenter`, `PermissionPrompt`, `SavePrompts` | Application, window | `PageRequests` keyed by page |
| Extensions and developer tools | `WindowExtensions`, `DeveloperController` | Window | `ExtensionPicker`, the two command enums |
| Profiles and settings | `ProfilesController` | Application | `ProfileDeletion`, `ProfileNames`, `SearchChoices` |
| Import | `ImportController` | Application | The imported tree, selection, placement, translation into tab edits, recovery |
| Mail, calendar and Live Folders | `AccountPreviews`, `SidebarPreviewsController`, `LiveFolderRefreshes` | Application, window | Refresh gate, per-profile registry, sign-in flows, the row plan |
| Media and capture | `PictureInPicture`, `CaptureController`, `CaptureLibrary` | Application, window | `MediaTargeting`, `MediaTray`, `CaptureSession`, `CaptureNotice` |
| Updates | `SoftwareUpdate`, `UnattendedRestart` | Application | `UpdateState`, `UpdateRelaunchPolicy`, `UpdateBanner` |
| Toasts | `ToastCenter` | Window | `ToastMessage` and where a toast shows |

The menu bar, shortcuts and context menus send a `WindowCommand`.
`CommandGate` decides whether the window's kind and what it is answering
allow it, and one handler per feature performs it. `BrowserWindowController`
keeps one action, `performWindowCommand`, in place of a selector per item.
The Find items have their own, `performFindCommand`, which the find bar's
field answers first while it is edited. An undocked Developer Tools window
answers `performWindowCommand` for the Developer Tools items alone.

## Behavior that changed

Each change follows its brief. Arc's behavior is unknown for the ones marked
as Ody's own.

- **Peek.** Reopening an archived Peek keeps its Archive record until the
  Peek holds a page. Before, the record went first and the page was lost
  when another Peek was up. An archived preview from another profile is made
  again in the destination's profile when it expands.
- **Requests.** A dialog or permission request belongs to its page. A window
  that closes no longer drops the requests of a page another window takes,
  and a request is answered once. The live engine still ends a JavaScript
  dialog itself when its page leaves a window, so there only a permission
  request is carried over.
- **Extension popup.** When a window starts showing another profile, the
  popup of the profile it left closes and the extension picker ends. Ody's
  own: before, a popup stayed over the other profile's page.
- **Developer tools.** Closing docked tools gives the page the keyboard only
  when its view is in a window.
- **Little Ody.** A Little window asks its focus owner for the keyboard and
  the page's host reports when it attaches, as in a regular window. Before,
  the view activated its page directly.
- **Profiles.** Deleting a profile the engine no longer lists is refused.
- **Calendar sign-in.** A Google Calendar sign-in belongs to the profile it
  started in. When its tab moves to another profile it is cancelled, as the
  Outlook sign-in already was. Ody's own.
- **Mail refreshes.** Deleting a profile cancels its Gmail and Outlook
  refreshes in flight.
- **Capture.** A cancelled region capture drops its finished selection at
  once.
- **Simulated restart.** Developer ▸ Simulate Software Update asks to quit
  first. The relaunch helper starts and the completed mark is written only
  when the quit commits. Before, a quit a page turned away left a helper
  that relaunched Ody at the next ordinary quit.
- **New Folder from the plus menu** goes through the same command as the
  Space menu's item, so it leaves the Library first.

## Exercising it

A debug-only [rehearsal](../tab-model/README.md#the-disposable-configuration)
driver had feature and service steps until brief 41 removed it. They ran in
the app's own process against real windows of an isolated copy. None pressed
a key or a mouse button. The steps and what the runs showed are kept as a
record.

| Step | Does |
| --- | --- |
| `features` | Reports each window's destination page, bar, find, switcher, Space editor, Peek, Little window, extensions, toast and undo titles. |
| `command`, `commandStates` | Perform a `WindowCommand` through the window's commands, or report the state the gate and handlers give a list of them. |
| `find`, `typeInBar`, `submitBar`, `switcher`, `peek`, `little`, `extensions` | Drive one owner by action name. |
| `editTheme`, `themeCoding`, `windowUndo` | Edit a Space's theme, compare the theme's JSON with saved samples, and undo or redo. |
| `profiles`, `imports` | Report and delete profiles, and read, route, place, commit and recover an import. |
| `previews`, `liveFolders` | Start and hold refreshes and sign-ins, and report what each profile holds. |
| `media`, `capture`, `updates` | Drive picture-in-picture, a capture and a scripted updater. |
| `menu` | Ask AppKit which responder a main menu item reaches from a window or its Developer Tools window, whether that responder enables it, and optionally send it. |

The stub's `popup`, `video` and `holdDocuments` controls stood in for an
engine-made window, a playing video and a document still loading, and its
`state` control counted the replies a page's dialog and permission request
got. They went with the driver.

What the runs showed, on the stub and on the live engine unless marked:

- **Commands.** Each command's state and target, with a split's focused pane
  and find per page. Zoom, the switcher's list, the bar's rows, and a theme
  edit with Undo and Redo. The theme's JSON equals the earlier type's for
  four samples.
- **Menu targets.** With the find bar's field edited, AppKit resolved every
  Find item to the field and enabled it. Find… selected the query, and on
  the live engine Find Next and Find Previous stepped the active match from
  1 to 2 and back. With the bar closed Find Next was off. In an undocked
  Developer Tools window ⌥⌘I's item and its F12 alternate reached the tools
  window and closed it, and Find Next had no target. The items were sent
  through `NSApp.sendAction`, not by a key press.
- **Waiting navigation.** With held creations (stub) the newest of two
  windows' addresses loaded in the window that got the page. A wait survived
  a selection change. A closed tab loaded nothing. An address entered during
  a quit's leave check loaded once after Keep Browsing.
- **Peek.** A Peek opened, expanded, closed to the Archive and reopened. On
  the live engine the Peek was the site settings page's, since no control
  clicks a link there.
- **Little Ody.** An engine popup became a Little window (stub) and a link
  opened one (live). The page moved to a regular window once. A window
  closed while its page was being made dropped the page (stub). The focus
  journal shows the host's attachment giving the page the keyboard.
- **Requests.** On the stub a JavaScript confirm and a permission request
  each followed their page to another window and got one reply there, and a
  confirm on a page a closing window handed over was answered in the window
  that took it. On the live engine the permission request followed its page
  and was answered once. The confirm did not: the engine dismissed it itself
  when its page left the window, so no dialog was up to answer after the
  move. A page closed with a dialog up left none behind on either engine, and
  the stub counted no reply for it. The closing-window case and the reply
  counts are the stub's only.
- **Extensions and developer tools.** A popup closed on a profile change and
  did not return (stub). Docked tools, inspect, a page closed with tools
  open, and an undocked tools window in a Little window.
- **Profiles.** The default profile and one in use were kept, and one in a
  pending move (stub, on imported saved data). A second delete of the same
  profile was refused.
- **Import.** A synthetic Arc sidebar and a Chrome fixture, two destination
  profiles, a repeated import and a kill between reserving a profile and
  committing. The owed history job resumed on the next launch.
- **Previews and Live Folders (stub).** A refresh held across a profile
  change landed in the profile it started for. Sign-ins ended with their tab
  or their profile.
- **Media and capture.** Picture-in-picture started when its page left the
  front and ended when it returned (stub). A region capture and the portrait
  popover ended on a tab change. A full-page capture put a JPEG on a private
  pasteboard and showed its toast.
- **Updates.** A scripted updater went from found to downloaded. A restart a
  page turned away started no helper. An unattended restart committed and
  the next launch showed Update Complete once.

## Limits

- No real key or pointer event reached a window. Hit regions, drags, hover
  timing, shortcut hints and reduced motion were not checked this way. The
  moved controls keep their code. Browser automation cannot attach to an Ody
  copy.
- The live engine did not run the preview and Live Folder steps, which would
  load Google, Microsoft and GitHub pages, nor picture-in-picture, which
  needs a video that plays without a gesture.
- No account signed in and no token was exchanged. No update was checked,
  downloaded or installed.
- No extension was installed in the live copy's profile.
- In a Little window the host attached before the selection's turn in every
  run, so its focus was applied by the attachment itself. A selection left
  waiting for a host, as regular windows show, did not occur there.

## Temporary adapters

None is left. Every adapter, its replacement and the evidence of its removal
are in the
[migration cleanup checklist](../../decisions/migration/cleanup/README.md#phase-6--feature-migrations).

Related: [Window presentation and page hosts](../presentation/README.md) · [Sidebar outline, rows and drops](../sidebar-outline/README.md) · [Native controls, tooltips and toasts](../native-controls/README.md) · [Navigation, find and site controls](../navigation/README.md).

Return to the [feature inventory](../README.md).
