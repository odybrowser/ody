# Sidebar state

The sidebar lists what you have open and what you have saved. Standard windows share
the same Spaces with their Favorites, pinned tabs and folders. Each keeps its
own unpinned tabs and its own selection.

Say two windows are open on the same Space and you select one single-pane pin in
both. Both sidebars mark it as selected, yet it has only one live page. The page
moves to the window that showed the tab last. The other window can keep a
dimmed picture of it. [Two windows, one live page](../../learn/page-ownership/README.mdx)
walks through that case step by step.

These are Ody implementation notes. The
[UI architecture](../../architecture/ui/README.mdx) shows where the stores, window owners and native views fit together.

**On this page**

- [Shared model and window selection](#shared-model-and-window-selection): what
  is saved, which window holds a page, and closing, archiving and restoring
- [Tab sharing](#tab-sharing) and [Folders](#folders)
- [Hover previews](#hover-previews): calendars, mail and recent pages
- [Window frame](#window-frame): window buttons, address field, toolbar, Site
  Controls and theme
- [Page presentation and recovery](#page-presentation-and-recovery): new
  windows, favicons, crashed pages and dialogs

## Shared model and window selection

`ApplicationScope` keeps the shared data in observable stores: a `TabStore`
for each profile's regular context and an `ApplicationStore` for the windows
and what the app keeps for itself. Each window has a `WindowScope` with its
selection and its pages. Each executable, `OdyLive` or `OdyStub`, hands
`AppEngine` its ODK implementation. The [tab model](../tab-model/README.md)
note describes the records and their edits, and
[State and ownership](../../programming/state/README.mdx) how a feature
changes them.

### Profiles, Spaces and tabs

A context's `TabStore` is the source of truth for its Spaces and their items.
A Space has a Favorites list and a pinned list, shared by every standard
window, and one unpinned list for each window that shows it. The engine owns
the profiles' names and the list of them; see [Profiles](../profiles/README.md).

An item is a tab or a folder. Pinning changes membership within a
context and keeps the tab ID. [Moving across profiles](../store-shell/README.md#moves-across-profiles)
creates new identities. A split is one tab with two
to four contents, and each content has an ID of its own that names its live
page while it has one.

### Saved titles and addresses

Each destination saves a title and an optional URL. A live page writes both back; a pinned tab
or a Favorite keeps its address and takes the title only while the page is at
it. While the page is elsewhere a pinned row reads "/ live title", as in Arc,
and goes back to the pinned title once the page is gone.

Tabs ▸ Reset all tabs in this Space loads the saved address again in every
pinned tab of the Space that left it, selected or not, as in Arc; the row is off
while none has.

A row and the window's title show the title tidied, as Arc's do, by the table
Arc bundles for 52 sites: the host without its `www.` names the site, and its
first rule whose path or fragment test passes gives a fixed title or removes
patterns from the page's, so a GitHub pull request loses " by author · Pull
Request #N · repo". A name the user gave the tab wins, a blank result leaves the
title as it is, and the saved title stays the page's own.

### Saving changes

A `TabStore` commit that changes records notifies the journal and then
the application. Each window checks its own selection and held pages.
[Storage](../storage/README.md#writing) writes structural changes promptly
and can coalesce title or address changes. The app schedules a capture of
window selection, recency and expanded folders after 2.8 seconds. Native
preferences keep the window frame separately.

SIGTERM, as from `kill` or launchd, ends the process without the quit path,
so changes still waiting for capture or a write can be lost.
SIGINT and SIGHUP quit as the Dock does.

### Which window holds a page

A `WindowScope` keeps the shown Space, the focused content per Space and
a projection of the pages held here. The coordinator allows one live
page per content in a context. Each pane of a split can have its own page.

When a window selects content held elsewhere, it can ask ODK to move
the page using [`move(toWindow:)`](../../reference/page/README.md#pagemovetowindow).
Core moves the engine tab between browser strips. The previous holder
gives it up only on success.

Before the page leaves, the window it leaves asks for its last frame
(`snapshot()`, a copy of the compositor surface, possible only while the page
draws there) and, while its sidebar still marks the tab selected, shows that
frame frozen and dimmed to 0.57 over the window background with an empty toolbar
strip.

The page also moves to a window that shows its tab:

- when the holding window selects another tab
- when the showing window becomes key
- when the holding window closes

Pages of Spaces not shown stay alive with their views detached, so the engine
sees them as hidden.

For a worked example of the handoff, including a move the engine refuses, read
[Two windows, one live page](../../learn/page-ownership/README.mdx). The
[`move(toWindow:)` reference](../../reference/page/README.md#pagemovetowindow) lists
what the caller must do.

### Closing a window

A closing regular window first tries to hand each page, shown or hidden,
and its Peek to another eligible regular window, as Arc's `tryToEjectWindowContentsForClosing` does:
to the window showing its tab that the page left last, as Arc takes its newest
placeholder, else to the first other window, an order that is Ody's own.

Then it asks the `beforeunload` handlers of the pages it still holds without
closing them, as Arc's `beginClose` does for a window of any kind, however many
are open: the pages of the last window, those of a Blank, Incognito or Little
Ody window, which hands none over, and a page the engine didn't move.

It asks through Chrome's unload controller, as Arc's
`tryToCloseSkipBeforeUnloadHandlers` does, so the pages of one profile ask in
Chrome's order rather than the tab order; the window's profiles ask one after
another, an order that is Ody's own.

A page that asks comes forward with "Leave site?". A Cancel keeps the window,
resets the profiles that agreed, and the pages that went stay where they went,
as in Arc. While it asks, the window takes no page back, even when a hidden page
it comes forward for shares a split with one that went, which is Ody's own.

Once all agree the window closes, and each page left runs its unload handlers as
Chrome's unload controller closes it, as Arc's `Window::Close` has it do; the
records stay. A window closed without being asked hands its pages over the same
way and drops the rest.

### Quitting

⌘Q and Quit first show Arc's "Quit Ody?" with Quit, Cancel and "Quit, and don't
ask again", which turns the warning off; Settings ▸ General ▸ "Warn before
quitting" turns it back on. It is on by default, LIKELY as in Arc, and a quit
from the Dock or at logout doesn't ask.

The [quit coordinator](../../programming/persistence/README.md#quit-in-the-right-order)
checks downloads and flushes the stores before asking pages to leave.
A refusal keeps Ody running. After approval it captures final session
links and flushes again before freezing storage. If that write fails,
Keep Browsing cancels the leave approval.

### Closing a tab

Close Tab ⌘W reads "Archive Tab" on an unpinned tab, as in Arc: the page,
wherever it lives, closes as the user would, and once it reports closed the
record leaves the tree for the Archive with the time, its Space, how it was
closed and its index.

A page whose `beforeunload` handler wants to stay asks first with "Leave site?"
and a Cancel keeps page, row and selection, as Arc does; the row's hover ✕ on
another tab brings that tab forward while it asks, as Arc selects it first. A
tab without a live page is archived at once.

The window returns to the previous tab if its page is live, else the tab above,
else below; another window that had the tab selected is left with no selection.

On a pinned tab the item reads "Close Tab", the entry stays and the page is
dropped without unload handlers, Ody's own choice. A page the engine closes on
its own is archived the same way. Pin Tab ⌘D toggles the section.

### Deleting a Space

Spaces have New, Rename and Delete without shortcuts; the last Space can't be
deleted. Deleting one asks "Delete your Space?" when it has tabs, then closes
all its live pages at once as the user would, as Arc does: pages without a
handler go at once, the ones that ask come forward with "Leave site?" one after
another, and every one is asked even after a Cancel. Any Cancel keeps the Space
with every row, with the pages already closed staying closed.

When every page is gone the tabs are archived, pinned too, and the window moves
to the neighbor Space. Its Archive entries stay. Its Peeks go without asking and
leave no entry, as in Arc, which runs their handlers and unloads them; Ody drops
them.

### The Archive

The Archive is a sidebar mode, as in Arc: Archive ▸ View Archive… replaces the
sidebar with one list across Spaces, grouped by day and newest first, each row
with the favicon, the title and the scheme-less URL, Restore and Delete on hover and in a
context menu, and the page stays live beside it.

Restore puts the tab back at the top of its Space's unpinned section, not
selected, with its page made on first selection from the saved URL and no
history; a tab whose Space is gone returns to the window's Space. Clicking the
row itself shows the page in a Peek over the list; see
[Peek](../peek/README.md).

Archive ▸ Clear Archive empties it after a confirmation.

#### Automatic archiving

Each tab carries the time a window last selected it; a sweep at launch and every
15 minutes archives unpinned tabs idle for their profile's interval, unless a
window has them selected.

Settings ▸ Profiles ▸ "Archive tabs after" offers Arc's 12 hours (the default),
24 hours, 7 days and 30 days, and there is no setting to turn it off. The value
is kept as Arc keeps it, in the app's defaults, as an entry per profile and one
value for the profiles without one; see [Profiles](../profiles/README.md).

A due tab with a live page is closed as the user would, so a `beforeunload`
handler can keep it: the tab comes forward with its "Leave site?", as for any
close. A kept tab counts as viewed at that answer and is not asked again for
another interval, Ody's own rule, after Arc's idle unload, which never prompts.
A tab whose page was already closing for another request is left alone and
read again at the next sweep.

### Restoring a closed tab

File ▸ Restore Last Closed Tab ⇧⌘T walks the window's own closed tabs, not the
Archive, as Arc's does. Each window keeps the last ten closes the user made
from it, in memory: ⌘W, a row's ✕, Remove Favorite and a closed Peek, whichever
window held the page.

The list goes with the window and at quit. A page that closes itself and a
deleted Space's tabs are not in it, as in Arc; neither are auto-archived tabs,
Ody's own choice, Arc's being unknown. Each close is also a step of
[Undo](../undo/README.md).

The item is enabled only while the window has something to bring back. A press
takes the newest. A tab that is open again, restored from the Archive or
expanded from a Peek, is selected, switching the window to its Space. One that
is gone returns where it was, selected, even after its Archive entry was
deleted, and leaves the Archive; when its Space is gone it lands at the top of
the shown Space.

It comes back with its back and forward history and the page from Chromium's
cache while Chromium still keeps the closed tab. That holds whichever window
held the page, Ody's own choice: Arc keeps the session ID in the window that
held the page, so a tab closed from another window loads fresh there.

Arc also selects a pinned tab again when its ⌘W left nothing selected; Ody
doesn't yet.

### Pages opened by other pages

A page a page opens, with a `target=_blank` link, `window.open` or a ⌘-click,
keeps the page the engine made for it, so `window.opener`, session storage and a
POST's data survive: Core inserts it into the opener's Browser in the background
and ODK reports it on the opener's page as an event carrying a ready handle,
the target URL and the disposition.

The app makes a tab for it that takes the page's ID and records the opener, and
places it as Arc does: after the opener's last descendant in the unpinned
section, where a pinned opener's group sits at the top.

A foreground open, every `window.open` and a popup that asked for a size
included, selects the tab when the opener's Space is the one shown; a ⌘-click or
middle click leaves the selection and the page loads in the background.

A pinned tab's foreground opens and a Shift-click from any tab go to a
[Peek](../peek/README.md) instead. Arc hosts sized popups as plain tabs too, so
there is no popup window.

A page out of sight, a tab the window doesn't show, opens a page only with a
click of its own: the open has to have used up the page's user activation, as
a `window.open` a few seconds after a click the user made before switching
away. This is Ody's own, by the author's decision of 2026-12-30: Arc's policy
turns away every open from a page that isn't shown, whatever the gesture. The
page the engine made is kept, with its opener, and its tab goes where a shown
opener's would, after the opener's last descendant in the same window. It is
never selected and the Space shown doesn't change, so the tab loads behind the
one the user went to, and a pinned opener's Peek waits on its tab. Any other
open from a page out of sight is still turned away, also on a site whose
pop-ups are allowed. The
[engine parity decision](../../decisions/engine-parity/README.md#a-pop-up-from-a-tab-out-of-sight)
has the signal and how it was checked.

A page that closes itself, as after an OAuth sign-in, is archived like a ⌘W, and
the next selection follows the opener as in Arc: the next tab below with the
same opener, else the one above, else the opener, before the previous tab.

The row shows Chromium's URL-derived title until the page has one, and the
address field the URL at once. Chromium's popup blocker stays on with its
default setting and no indicator; Arc lets no-gesture opens through from the
visible page, which isn't copied.

### Pages that ask to be shown

A page that asks to be shown, with `window.focus()` from its opener or by a
`window.open` that reuses it as a named target, is reported by ODK as an
event on that page. The window holding the page selects its tab, switching to
the tab's Space when another is shown, and comes to the front, as Arc does: it
switches Spaces for both calls and raises the window that already shows a
reused named tab rather than showing the page twice.

Arc does nothing for a `window.focus()` on a tab already shown; the engine
reports both calls the same way, so Ody raises the window for that too. Chromium
grants the request only to a caller with a recent gesture or to the page's
opener, so a page can't pull the selection to itself from the background.

## Tab sharing

While a page shares a tab, the shared tab's row has a solid yellow ring,
selected or not, in place of Developer Mode's yellow and black dashed one, which
shows only on the current tab or one the window shows, as Arc's. It follows
Chrome's own tab alert for a captured tab, which Core reads as the tab's
traits, as Arc's engine does.

Chrome's tab-sharing bar isn't drawn, as in Arc. Each tab Chrome would give
"Share this tab instead" gets a button on its row under the pointer, before
the close button, and so does the shared tab. A click selects the tab and
switches the share to it.

Which tabs get it is Chrome's rule: every other loaded tab in the capturing
page's profile, the capturing tab only when the page asked for its own tab, and
none that policy blocks or when the page asked not to switch. As in Arc's
engine, the profile is the capturing page's, where Chrome takes the last used
one.

There is no stop button: the site stops its share, and closing the shared tab
ends it.

## Folders

Use **Tabs ▸ New Folder…** to name a folder in a Space’s pinned section.
The sidebar’s **+** and Space menus start an inline rename. A folder’s context
menu can rename it, change its icon or add a nested folder. Selected rows can
be grouped into a folder together.

Folders nest up to seven levels. Drop a row onto a folder to append it, or
between rows to set its position. Dropping into a collapsed folder keeps it
collapsed. If the active tab is inside, its row stays visible through its
ancestor folders. Numbered tab shortcuts follow visible rows. Command Bar
search also finds tabs inside collapsed folders.

Hover over a collapsed folder to search its tabs, including tabs in nested
folders. The preview lists them by last visit and filters by title or URL.
Click a result or use the arrow keys and Return to open it. Escape dismisses
the preview.

The context database stores each folder’s title, icon and ordered children.
The application database saves each regular window’s expanded folders. Deleting a
nonempty folder asks for confirmation and archives its tabs. **Edit ▸ Undo**
restores the folder tree in order.

## Hover previews

Hover a pinned tab or Favorite of a supported service to see its events,
messages or recent pages without opening it. Each preview has a switch in
**Settings → General → Previews Settings…**; the recent-page previews share one.

### Google Calendar previews

Hover a pinned Google Calendar tab or Favorite and choose **Connect Calendar**. Sign in with Google in the new Ody tab.

After you connect, Ody returns to your previous view. The card shows six hours
of events from the primary calendars connected to this Ody profile.

Click an event to open it in the pinned tab, **Join** to open its call in a new
tab, or **+** to create an event. The preview refreshes automatically. Use the
gear to sign out or add another account.

Turn **Google Calendar** on or off in **Settings → General → Previews Settings…**. **Google Calendar Previews** in Site Controls toggles the site preview. Connecting an account requires a build configured with a Google desktop client.

### Notion Calendar previews

Hover a pinned Notion Calendar tab or Favorite to see the same primary calendars connected to Google Calendar previews in this Ody profile. Use **Connect Calendar** or the gear to manage those accounts.

Account changes apply to both previews. Click an event to open it in the source
tab, **Join** to open its call in a new tab, or **+** to create an event in
Notion Calendar.

Turn **Notion Calendar** on or off independently in **Settings → General → Previews Settings…**. Connecting requires the same Google desktop client as the Google Calendar preview.

### Gmail previews

Hover a pinned Gmail tab or Favorite to see unread messages for its account. The list excludes Social and Promotions. Select a message or **New Email** to open it in the same tab. A red dot on a Gmail Favorite means a message arrived after you last viewed that Favorite. Opening it clears the dot while the messages stay unread in Gmail.

Turn **Google Mail** on or off in **Settings → General → Previews Settings…**, or use **Gmail Previews** in Site Controls. If Ody cannot load the feed, the card shows an unavailable message.

### Outlook Calendar previews

Hover a pinned Outlook Calendar tab or Favorite and choose **Connect Calendar**. Sign in with Microsoft in the new Ody tab. The card shows events from the connected account’s default calendar. Click an event to open it in the source tab, **Join** to open its call in a new tab, or **+** to create an event.

Personal and work calendars connect separately in each Ody profile. Use the gear to sign out of Calendar. You can also turn the preview off in **Settings → General → Previews Settings… → Outlook Calendar**.

### Outlook Mail previews

Hover a pinned Outlook mailbox or Favorite and select **Sign In** in the preview. After you grant read access, the card shows up to 25 unread Inbox messages. Select a message or the **+** button to open it or compose in the source tab. Right-click the card and select **Disconnect Outlook** to remove its saved connection.

Each Ody profile has separate personal and work Outlook connections. A shared-mailbox pin previews the inbox of the connected account. **Settings → General → Previews Settings… → Outlook Mail** controls the preview. Sign-in requires a build configured with Ody’s Microsoft application ID.

### Recent-page previews

Hover over a pinned Linear, Notion or Figma tab or Favorite to see recent
pages from its profile. Linear shows visits from the last 30 days, including
chats, and skips pages titled exactly `Inbox` or `Linear`. Each row shows
the visit age. Issues also show their ID. Selecting a row opens it in the
hovered tab. The **+** button opens Linear’s New Issue page there.

Notion and Figma show recent documents and open the selected URL in a new
tab in the current Space. Ody shows up to five results from the newest 100
matching history entries. The stub uses visits from the current run.
Chromium uses the profile’s saved browsing history.

**Settings → General → Previews Settings…** has a switch for folders and a
shared switch for recent pages. **Site Controls** can turn an individual
site’s previews off. Ody remembers that choice when the shared switch is
turned off and back on.

## Window frame

### Window buttons

The window has no title bar. As in Arc, the sidebar's header has window buttons
of its own (`WindowStandardButtons`), made with AppKit's factory and laid out
there, their centres 24 pt down at x 20, 43 and 66. Away from the pointer a
disc covers each and the group is at 10% over light content and 33% over dark;
under the pointer they are the system's.

The window's own buttons are hidden outside full screen. The window takes them
at its creation, as Arc's does: once the header's exist, AppKit hands those out
in their place. The Library's rail has a set too.

### Page card

The sidebar is 241 pt wide to start and drawn straight on the window's surface,
which also frames the page: a card flush with the sidebar and 10 pt in from the
other edges, with 6 pt corners, no border and a soft shadow.

Under a page the card is opaque white, or black in a dark window, and over that
is the page's root background colour from Chromium's compositor frames, none
until the page's first frame, as Arc's engine reports it.

A page that has not painted yet is covered by Arc's placeholder, the same white
or black, until its first frame or for 3 s at most, so a new page never shows
the frame its recycled compositor last drew for another; a page that has painted
is never covered again. The card is already opaque while a selected tab's page
is being made.

With no tab selected it is Arc's `emptyWindowContentBackgroundColor`, white at
66.6% over the Space's theme, or 10% in a dark window, with the same shadow.

The header row and that frame drag the window, and a double-click there does
what System Settings asks of a title bar. Hiding, floating, resizing and
swiping the sidebar are in [Sidebar motion](../sidebar-motion/README.md).

### Address field and toolbar

The sidebar's toggle, back, forward and reload sit in the header beside the
window buttons, over a field that shows the page's host without a leading `www.`. A click on the field
opens the command bar, and the pointer over it shows copy link and Site
Controls, which the permission prompt hangs from. As in Arc, both stay drawn
while the prompt or Site Controls is up.

View ▸ Show Toolbar (⇧⌘D) moves all of that into a 32 pt bar along the top of
the card. The setting is one for every window and kept across launches, under
Arc's key `topBarURLEnabled`.

A page's loading shows as Arc's pill, in the margin above the card; that place
is Ody's own.

### Site Controls

Site Controls starts with Arc's row of page actions for the page it is on:
Share, Copy URL, Capture a portion of this page and Capture the full page,
which turns into Capture in Portrait Mode while ⌥ is held.

As in Arc, Share opens the system's sharing services as a menu at the pointer
and leaves Site Controls open, and is dimmed for a page that is not on the web
or is on `localhost`; the other three close Site Controls first. Arc shows New
Boost in place of Copy URL while its Boosts are on.

Site Controls ends with the connection's state, Secure or Insecure, and a "…"
menu. As in Arc, the state is a button either way: it closes Site Controls and
shows the page's certificate in macOS's certificate panel, as a sheet on the
window, and does nothing for a page without one, such as an `http:` page.

A page reached past a certificate error shows the chain that failed. The engine
shows the same sheet for the error page's own certificate link and for
DevTools', and falls back to Chromium's certificate viewer for a chain macOS
can't read.

#### Clear Cache and Clear Cookies

The "…" menu starts with Clear Cache and Clear Cookies, which View ▸ Clear
Cache and Refresh and Clear Cookies and Refresh also run.

- **Clear Cache** deletes nothing, as in Arc: it is Force Refresh, a reload from
  the network.
- **Clear Cookies** removes all of the site's data, not only its cookies:
  cookies for the whole registrable domain, and storage, service workers and
  cached responses for the page's origin, in the page's profile; the page then
  reloads from the network.

Neither asks first, and Site Controls stays open.

### Reload menu in Developer Mode

On a Developer Mode page reload has a chevron beside it, as Arc's. Its menu
ticks Reload or Refresh (Ignore Cache); choosing one reloads that way and
reload itself does the same from then on, kept for the app under Arc's key
`devModeReloadState`. Clear Cookies and Refresh below them runs once and
leaves the tick alone.

Whether Arc's ⌘R follows the tick wasn't tried; Ody's doesn't.

### Toolbar colour

The toolbar takes its page's colour by Arc's rule. The colour is one pixel of a
thumbnail of the page: its top right corner, one row down. The thumbnail is
Chrome's tab preview of the whole page view, scaled down and sent through JPEG,
so a hairline at the page's edge blends into its neighbours. Nothing else is
read: not `theme-color`, not the favicon, not the page's background.

- **When.** A page is sampled while its toolbar shows it: 250 ms after it
  starts being shown, unless its colour is under half an hour old; after a
  document loads; and a second after a navigation inside one. Scrolling and a
  page that recolours itself don't sample. The two load moments are Ody's own,
  set near the delays measured in Arc, whose triggers aren't decoded.
- **Settling.** Every sample shows at once. One that differs from the sample
  before it, and from the host's cached colour, asks for another 400 ms later,
  at most four times.
- **Cache.** A settled colour is kept by a hash of the page's host, in the
  app's defaults under Arc's key `TopBarColorCache` and in its format, the 50
  used last. It shows when a toolbar meets a page it has no sample for; with
  neither, the toolbar starts white.
- **Drawing.** The colour is drawn as sampled. A sample fades in over 0.18 s; a
  tab switch and showing the toolbar don't animate. Text and icons are white at
  0.75 or black at 0.6, whichever contrasts more with the colour by WCAG, white
  on a tie, whatever the app's appearance. With no page the empty card shows
  through, which is Ody's own.
- **Toolbar hidden.** Nothing takes the colour and no page is sampled.

| Layer | What it holds |
| --- | --- |
| UI | The toolbar's colour, its fade and its foreground; `Features/Presentation/`: per-page state, the sample rule and the cache, with the requests in `macOS/TopBarColorClient.swift` |
| ODK | A page's `requestThumbnail()` and `thumbnail` event |
| Core | The thumbnail request, into Chrome's own tab thumbnail, and an event for every thumbnail Chrome makes of the page |
| Chromium | `features::kTabHoverCardImages` is turned on, which gives a tab its thumbnail helper; patches 0015 and 0016 give its thumbnails ArcCore's rules ([Recent-tab switcher](../tab-switcher/README.md)) |

### Permission prompts

The prompt always hangs from wherever the address is. With the toolbar hidden
and the Library open there is no address on screen, so, as in Arc, no prompt is
drawn and the request waits. Ody shows it when the Library closes; Arc holds it
until the sidebar is next shown or hidden. With the sidebar hidden, as in Arc,
it slides in for the prompt and stays while the prompt is up.

### Theme and colours

The surface is the Space's theme, drawn as Arc draws it. At the bottom is the
window's material, which shows the blurred desktop while the window is active
and is opaque otherwise. Over it lie an underlay, the theme's colours at the
alpha its intensity gives, and its texture.

A theme is a value in the shape Arc stores (`WindowTheme`): a gradient or a
single colour with its intensity, texture and translucency style, the appearance
of the chrome over it, and the palettes the chrome's colours come from.

Each Space keeps its own, and a window shows its Space's. A Space without one
shows Arc's default theme: a light and a dark gradient, chosen by the system's
appearance. A theme is made in the [theme editor](../space-theme/README.md). The
four textures are Ody's own, generated to match Arc's.

What is drawn over the surface takes few colours from the theme, as in Arc. A
theme carries a light and a dark palette, and the appearance of its content
picks one.

- Row titles are the palette's title colour.
- A Space's icon, beside its name and when current in the dock, is the palette's
  strongest colour (`maxContrastColor`), as are the placeholder favicon and
  badges.
- Everything else is black over light content and white over dark, at fixed
  alphas: the Space's name 45%, the field's prompt 30% with its magnifier at
  40%, New Tab 30% or 45%, the header's icons 57% or 59%.

### The dock's + menu

The dock's "+" opens Arc's menu above it, inside the sidebar: New Space, New
Folder, New Boost, New Split and New Tab, with what Ody lacks greyed. Arc's
New Easel is left out.

Like the command bar, it goes by the app's light or dark, not the theme's
content, and takes that side of the window's palette: the card is
`backgroundExtra`, the chosen row and the dividers `hover`, the shortcuts
`subtitle`. It is an AppKit popover with its arrow hidden, so its rim and
corners are the system's, where Arc's draws a small arrow of its own.

### Editing the address

With the toolbar hidden, clicking the sidebar’s address field opens the
[command bar](../command-bar/README.md) over that field. Pressing ⌘L opens
the centered bar.

## Page presentation and recovery

### New and restored windows

A new window opens with nothing selected and the command bar open, so no page
is made until a tab is picked: on the key window's Space, a step down and right
of it.

With no window open, from the Dock icon or New Window, it opens on the last
focused Space, a step on from the frame the last window closed at, as Arc's
does; a link from another app opens its window the same way with the link's tab
selected and no command bar.

Only the window a launch opens with none to restore selects a tab, the first
unpinned, else the first pinned, which is Ody's own. A restored window comes
back on its saved Space with nothing selected and no page, as Arc does.

A selected tab without a page shows the window background and its saved URL in
the address field; Arc shows Chromium's blank view and `about:blank` there,
which isn't worth copying.

### Sidebar rows and favicons

A sidebar row looks the same whether its page exists or not, as in Arc, and a
tab with no title yet reads "Untitled". The row starts with the favicon
Chromium's favicon driver chose for the live page, wherever the page lives, else
the favicon the tab's page last showed, kept beside the sidebar file as Arc
shows it after a relaunch, else an empty tile.

The page also carries Chromium's security level for its visible URL, neutral,
secure, warning or dangerous; Site Controls shows secure as Secure and the rest
as Insecure.

### Crashed pages

A page whose renderer has died, crashed, killed or out of memory, shows a
native crashed page with a Reload button in place of the engine's view, in the
window and in a Peek, until a reload starts a new renderer.

Arc replaces Chrome's sad tab in its engine, which reports only that the
renderer is gone and later that a new one is ready; its app keeps the crashed
state and draws its own page. Ody does the same: Core reports both events, ODK
keeps the state, and a Chromium seam like the one for permission prompts stands
in for Chrome's sad tab, which wants a BrowserView and aborts without one. The
words on the page are Ody's own.

### Page dialogs

A page's `alert`, `confirm`, `prompt` and "Leave site?" show as Arc shows them:
one panel centred on the window over a scrim that covers sidebar, toolbar and
page alike, with Chrome's words, "host says" above the message, OK and Cancel, a
prompt field with its default text selected, and "Reload site?" for a reload.
Enter accepts and Esc cancels; Esc does nothing to an alert.

The window's own commands wait while the panel is up, other windows and quit
stay usable.

Chrome's dialog managers keep their policy:

- An `alert` from a page that is hidden or in a window that is not key returns
  at once and its panel waits until the page is shown in a key window.
- A hidden `confirm` or `prompt` is cancelled at once.
- A navigation or a tab switch under a dialog dismisses it.
- A page that is the Browser's active tab behind a tab with no page keeps its
  alert waiting, an Ody quirk.

From a page's seventh dialog on the panel offers "Don't show this again",
which answers that page's later dialogs unasked for the rest of its life, as
Arc's does.

Arc replaces Chrome's two dialog views in its engine and draws the panel in its
app; Ody does the same through `SetNativeDialogFactory` for the app-modal view
and patch 0008 for the tab-modal one, both reaching the page's observer with a
reply to call once and a dismissal when the engine closes the dialog.

The panel's colours follow the system appearance, Ody's own; Arc's is dark.

### Engine assertions

The engine is built without DCHECKs, as Arc ships. A Blink assertion that is
wrong for a valid layout killed renderers on real pages, and Chromium has
thousands more like it; `chromium/args.gn` turns them off and keeps the
dangling-pointer detector on explicitly, since its default follows DCHECKs.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. Members of files that
brief 41 retired keep the names they had, and the lists say who holds the
rule now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Sidebar rules

From `BaseModels/SidebarMode.swift`, now `Features/Sidebar/SidebarMode.swift`.

- **`SidebarMode`**: Arc's two saved modes of a window's sidebar: docked beside the page, or hidden.
- **`SidebarPresentation`**: How a window shows its sidebar, as Arc derives it: a hidden one floats over the page while the pointer or the sidebar itself asks for it. Never saved.

From `SharedWindowsFeature/SidebarViewPreferences.swift`, now `Features/Sidebar/SidebarViewPreferences.swift`.

- **`SidebarViewPreferences`**: As Arc's, at the top of `windows.json`: what a new window's sidebar starts from, which is what the user last set in any window.
- **`SidebarViewPreferences.defaultWidth`**: The width Arc's sidebar was measured at; its reset width is another, `SidebarResizeState.resetWidth`.

### Archive rules

From `Archive/AutoArchiveThreshold.swift`, now `Features/Archive/AutoArchiveThreshold.swift`.

- **`AutoArchiveInactiveThreshold`**: Arc's `Archive.AutoArchiveInactiveThreshold`, the four it offers for tabs; its `never` and debug cases sit behind flags.
- **`AutoArchiveThresholds`**: Arc's defaults keys and case names: the profile's entry, else the value for every profile, else 12 hours. Arc keys the entries by its profile value; Ody's are keyed by profile ID.
- **`AutoArchiveThresholds.set`**: As Arc: the profile's own entry is written first. True when Arc then asks whether the change is for every profile: there are several and the stored entries now disagree. Otherwise the value for every profile is written too, which changes each profile without an entry of its own.
- **`AutoArchiveThresholds.setForAll`**: Arc's "All Profiles": an entry for each of `profiles` and the value for every profile; other entries stay.

### Tab rules

From `FaviconCache.swift`, split into `Features/Tabs/FaviconFiles.swift`, `Features/Tabs/macOS/FaviconCache.swift`.

- **`FaviconFiles`**: PNGs in `favicons/<tabID>.png` beside the sidebar file, as Arc keeps its sidebar and archive favicon caches apart from its sidebar store. Read on demand, written when a page shows a new one, pruned to the tabs that still exist.

From `TidyTabTitles/TidyTitleConfiguration.swift`, split into `Features/Tabs/TidyTitleConfiguration.swift`, `Features/Tabs/TidyTitleRules.swift`, `Features/Tabs/macOS/TidyTitleRules+Bundled.swift`.

- **`TidyTitleConfiguration`**: Arc's `TidyTitleConfiguration`, in its shape: a site's rules for the title its tabs show.
- **`TidyTitleRules.bundled`**: What Arc 1.175.0 bundles as `tidyTitles` in its `web_content_behavior.json`, by host.
- **`TidyTitleRules.tidyTitle`**: As Arc's: the host without its `www.` names the site, whose first rule that matches the address makes the title, and a blank one is none.

### Files outside the feature folders

`SidebarSnapshot.swift` held these members until brief 41. The shapes live on
in the reader of older data, as `LegacySidebarFile` and `LegacyWindowRecord`
in `Features/LegacyImport/macOS/`, which reads `sidebar.json` and
`windows.json` once on the first launch after an update.

- **`SidebarSnapshot`**: The on-disk shape of `SidebarState`: items in display order, each with its parent and children.
- **`SidebarSnapshot.Containers`**: Arc's `sidebar.containers` past the global one, which is the rest of the file: an ordered dictionary written as key, value, key, value, as Arc's is. A value holds its Spaces and its items as the global sidebar does.
- **`SidebarSnapshot.Item.savedTitle`**: As Arc's: the item's `title` is the user's name and `savedTitle` the page's. A file from before names had only the page's, under `title`.
- **`SidebarSnapshot.state`**, at `if let pinnedRootID = space.pinnedRootID, state.tree[pinnedRootID]?.childIDs.isEmpty …`: A file from before Arc's shape was matched, when a window's own Space had a pinned root, always empty.
- **`WindowRecord.expandedItems`**: Arc's per-window `expandedItems`: the folders open in this window.
- **`WindowRecord.selectedTabID`**: Ody's own key: the tab the window showed, which comes back shown with its page when the last session does.
- **`WindowRecord.init`**: The dates are by tab ID string, so each is a JSON object; a file from before them has none, and one from before the sidebar's mode and width has a docked sidebar of the default width.
- **`WindowRecord.init`**, at `style = (try? values.decode(WindowStyle.self, forKey: .style)) ?? .standard(sidebarC …`: As Arc's: a style that doesn't read, as a hot key's Little window's, is a standard window's.

`SidebarState.swift` held these members until brief 41 retired it. The
reader of older data keeps the record shapes with a `Legacy` prefix. The rules
are product behaviour, kept now by the edits in `OdyDomain/Edits` and the
owners the [feature owners](../feature-owners/README.md) note names. Where
the [tab model](../tab-model/README.md) changed a rule, as for Favorites,
which belong to a Space, and for unpinned tabs, which belong to a window,
that note has the current one.

- **`SidebarContainerType`**: Arc's `SidebarContainerType` for a window's own sidebar, by window ID.
- **`SidebarContainerType.incognito`**: Never saved, as Arc's.
- **`SidebarContext`**: Arc's `StandardWindowState.SidebarContext`: the sidebar a window shows.
- **`WindowStyle`**: Arc's `WindowStyle`, coded as Arc's: the case's name over its state.
- **`SidebarProfile`**: What the sidebar keeps for a profile: its Favorites, as Arc's `topAppsContainerIDs`. The engine owns the list of profiles and their names.
- **`SidebarProfile.pendingName`**: A name the engine hasn't taken yet: an older sidebar.json's, or a new install's "Personal".
- **`SidebarProfile.dismissedFavoritesHint`**: Ody remembers dismissal for the profile that owns these Favorites.
- **`SidebarSpace.pinnedRootID`**: None in a window's own sidebar, as Arc's, whose Space there has only an unpinned container.
- **`SidebarSpace.CustomInfo`**: As Arc's `customInfo`, which also holds the Space's icon.
- **`SidebarSpace.theme`**: As Arc: a Space without a theme shows the default.
- **`SidebarTab.MuteStatus`**: Arc's `MuteStatus`, written once the tab was muted or unmuted.
- **`SidebarTab.openerID`**: Kept after the opener is gone, as Arc keeps its grouping.
- **`SidebarTab.activeTabBeforeCreationID`**: As Arc's: the opener, else the tab shown when this one was made.
- **`SidebarTab.customTitle`**: Arc's item `title`: the user's name for the tab, which wins over the page's, `title` here being Arc's `savedTitle`.
- **`SidebarTab.icon`**: Arc's `customInfo.iconType`, drawn in place of the favicon and kept as a Space's icon is: an SF Symbol's name or an emoji.
- **`SidebarTab.muteStatus`**: Arc's `savedMuteStatus`, given to the tab's next page.
- **`SidebarTab.isAt`**: Whether `other` is this tab's saved address, ignoring a trailing slash on a bare host.
- **`SidebarArchivedTab.Source`**: Arc's `ArchivedItemSource`, stored as Arc's is: the Space the item was in, or a Blank Window's own sidebar or a Little window, which are gone with their windows.
- **`SidebarArchivedTab.source`**: Nil for a Favorite's, which belongs to the profile: Arc files them under no Space.
- **`SidebarArchivedTab.init`**: A file from before `source` has the Space's ID alone.
- **`SidebarFolder.icon`**: Arc's `customInfo.iconType`, rendered as a monochrome mask on the folder's front flap.
- **`SidebarItem`**: A node of the sidebar tree. A tab entry takes its tab's ID, so moves keep identity.
- **`SidebarTree.descendants`**: Items under `id` in display order, depth first.
- **`SidebarTree.insert`**: Two windows can bring back one Archive entry; Arc's sidebar also takes an ID once.
- **`SidebarTree.remove`**: Removes the item and everything under it. Returns its position in its parent.
- **`SidebarTree.move`**: Appends when `index` is nil.
- **`SidebarState`**: The app's source of truth for the sidebar. Windows hold selection only.
- **`SidebarState.archive`**: Oldest first.
- **`SidebarState.containers`**: Arc's containers past the global sidebar, which is the rest of the state: a window's own sidebar, one Space with only its unpinned tabs. Their roots are in `tree` with the global ones.
- **`SidebarState.hasMultipleProfilesInUse`**: Arc's `hasMultipleProfilesInUse`.
- **`SidebarState.allSpaces`**: The global sidebar's Spaces and the windows' own.
- **`SidebarState.maxFolderDepth`**: Arc's `canMoveItems` enforces `depth(target) + childrenDepth(item) < 8` (up to 7 folder levels).
- **`SidebarState.folderAncestors`**: Ancestor folder IDs of `id`, from its nearest enclosing folder up to the outermost.
- **`SidebarState.containerDepth`**: 0 for a global Space's pinned root, 1…7 for folders inside it, nil for non-pinned containers.
- **`SidebarState.subtreeFolderDepth`**: 0 for a tab or split view; 1 for a leaf folder; 1 + max child depth for nested folders.
- **`SidebarState.canMoveItem`**: As Arc's `SidebarData.item(_:canHaveContext:)` and `canMoveItems`: folders live only in pinned sections at depth `< 8`, and never inside themselves.
- **`SidebarState.topLevelItemIDs`**: Drops items whose ancestor is also in `ids`, keeping the original order.
- **`SidebarState.addContainer`**: As Arc's: an untitled Space on `profileID` with only an unpinned container, and no theme or Arc's incognito one.
- **`SidebarState.removeContainer`**: As seen in Arc: its tabs go with it, not to the Archive.
- **`SidebarState.removeTab`**: As seen in Arc: a Blank Window's last tab, and any incognito tab, closes without an Archive entry.
- **`SidebarState.keepsAddress`**: Pinned tabs and Favorites keep their saved address, as in Arc.
- **`SidebarState.takesFavicon`**: As Arc: a tab that keeps its address takes a favicon only from its own site, and once it has one and the page can go back, only from the saved address itself.
- **`SidebarState.favorites`**: The Space's profile's Favorites, shown in every Space of the profile as Arc does.
- **`SidebarState.isSelectable`**: A window on `spaceID` can select the Space's own tabs and its profile's Favorites.
- **`SidebarState.tabs`**: The Space's own tabs, pinned then unpinned.
- **`SidebarState.selectableTabs`**: Favorites, pinned, then unpinned: the order of the sidebar and of ⌘1–⌘9, as in Arc.
- **`SidebarState.removeProfile`**: As Arc: the profile's Favorites go with it, not to the Archive. A profile with a Space stays.
- **`SidebarState.removeSpace`**: The last Space stays.
- **`SidebarState.turnSpaceIntoFolder`**: As Arc's `turnSpaceIntoFolder` reads: a folder with the Space's name at the top of the destination's pinned list takes the Space's pinned items, a "Today" folder last in it takes its Today tabs if it has any, and the Space goes, with nothing archived.
- **`SidebarState.undoTurnSpaceIntoFolder`**: As Arc's `undoTurnSpaceIntoFolder(undoInfo:)` reads: the Space made again with its ID where it was, and what the two folders hold now back in its lists.
- **`SidebarState.restoreSpace`**: The snapshot is in sidebar order, so every parent is back before its children. As Arc: a Space with the ID takes the record in place, and the Archive rows the delete made stay.
- **`SidebarState.openTab`**: As Arc: after the opener's last descendant; a pinned opener's group sits at the top of the unpinned section, a Favorite's at the top of the shown Space's, and a split pane's after its split, as seen in Arc.
- **`SidebarState.insertTab`**: Where an Archive Peek's Expand lands, as in Arc.
- **`SidebarState.archiveTab`**: As Arc: the next tab below with the same opener, else the nearest above, else the opener.
- **`SidebarState.archivePage`**: A page without a row, a Peek's.
- **`SidebarState.replaceArchiveRow`**: Arc keys its Archive by the item's ID: a tab an undone Delete Space brought back, archived again, replaces its row, which moves to the newest end as the list keeps archive order.
- **`SidebarState.archiveSource`**: As Arc picks it by the window's style: a Blank Window's items are filed under its sidebar and a Little window's under Little Arc, not their Space.
- **`SidebarState.restoreArchived`**: To the top of the Space's unpinned tabs, as Arc's Restore. A tab an undone Delete Space brought back still has its row, and moves there as it is; one in a split takes its split whole, as Ody's other moves do, Arc's not seen here.
- **`SidebarState.reopenTab`**: As Arc's ⇧⌘T: back where it was, or at the top of `fallbackSpaceID` when that place is gone, and out of the Archive if it is still there.
- **`SidebarState`**, at `` /// The unpinned tabs idle for their profile's `age` and not shown anywhere; shown a … ``: Tabs in `shown`, and tabs without a stamp yet, are stamped instead of archived.
- **`SidebarState.tabsDueForArchive`**: The unpinned tabs idle for their profile's `age` and not shown anywhere; shown and new tabs count as viewed now. Arc has no off.
- **`SidebarState.togglePin`**: A move to the end of the other section. As seen in Arc, a split's tab takes its split whole, and an unpinned split goes to the top of the list.
- **`SidebarState.favoriteTab`**: Into the profile's grid at `index`, where a drop lands in Arc; appended when nil, as Arc's Favorite Tab does. As seen in Arc, a split's tab takes its split whole.
- **`SidebarState.moveFavorite`**: As seen in Arc: last in the other profile's grid, with its ID.
- **`SidebarState.unfavoriteTab`**: To the top of the Space's unpinned section. Arc moves it to that section; the position is Ody's own.
- **`SidebarState.favoriteEntries`**: The profile's Favorites as its grid shows them: a split is one tile.
- **`SidebarState.renameTab`**: As seen in Arc: an empty name gives the tab back its page's title.
- **`SidebarState.duplicateTab`**: As seen in Arc: the copy right below, with the tab's name and icon, or at the top of the shown Space's Today for a Favorite's. A pin that left its address gives a pin at the page's, without the name.
- **`SidebarState.setPinnedURL`**: Arc's `updateSavedTabURL`: the address a pinned tab or Favorite opens at, whatever its page shows.
- **`SidebarState.setSavedPage`**: Write-back from a live page. A tab that keeps its address takes the title only while the page is at it.
- **`SidebarState.createFolder`**: Appends to the end of `parentID` when `index` is nil, as Arc's `SidebarContainer.insertItems` resolves `-1`.
- **`SidebarState.duplicateFolder`**: As Arc's `duplicateItem` reads: a copy right below with the folder's name and icon, holding copies of everything in it, nested folders and splits too.
- **`SidebarState.createFolder`**: As Arc's `createFolderFromItems`: wraps `itemIDs` in a new folder in `spaceID`'s pinned section (or their shared parent folder when all live in one), appending at the end.
- **`SidebarState.renameFolder`**: As Arc's `WindowData.updateCustomTitle` / `SidebarList.readableTitle`: an empty rename keeps the folder's previous non-empty title, or falls back to "Untitled" when it had none yet.
- **`SidebarState.newSpaceFromFolder`**: As Arc's `newSpaceFromFolder(itemID:)` reads: a Space with the folder's name, in its profile and last in the dock, takes what the folder held as its pinned items, and the folder goes.
- **`SidebarState.closedFolder`**: Captures a folder's hierarchy for Undo before its tabs are closed or removed.
- **`SidebarState.restoreFolder`**: The snapshot is in sidebar order, so every parent is back before its children.
- **`SidebarState.visiblePinnedRows`**: Pinned rows visible in `spaceID`, expanding folders in `expanded` and peeking collapsed folders that contain a target in `peekedTargets` (selected tab or active Peek).

Related: [Two windows, one live page](../../learn/page-ownership/README.mdx) · [Page reference](../../reference/page/README.md) · [Peek](../peek/README.md) · [Sidebar motion](../sidebar-motion/README.md) · [Favorites](../favorites/README.md) · [Saved state and recovery](../saved-state/README.md).

Return to the [feature inventory](../README.md).
