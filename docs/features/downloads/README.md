# Downloads

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Chromium downloads the files, as it does in Arc: its own delegate picks the
name and folder, writes the `.crdownload` file and renames it, quarantines the
result, keeps the history per profile, asks before a site downloads several
files at once through the permission prompt, and badges the Dock icon. Ody adds
nothing to that path and replaces none of it. What it adds is the list.

Core has one downloads object per profile, as ArcCore has per browser context:
an observer of every item of the profile's download manager, which reports the
downloads Chromium's history brought back, then each one created, updated and
removed, each as a snapshot of what ArcCore's download item reads: the item's
GUID, state, bytes received and expected, speed, seconds left (−1 while there is
no estimate), target path, source URL and its registrable domain, start time,
whether it is paused, done or resumable, and the page that started it. The
source URL is ArcCore's: the address that page shows while it is open, else
the file's own. It pauses, resumes, cancels and
removes by GUID. Every event is posted, as ArcCore posts its delegate's. This
Chromium loads the history only when a download UI asks for it, so the object
asks when it starts, as Chrome's bubble and downloads page do. ArcCore's hook
for the file name is left out: Arc's app answers it at once with the default.

ODK carries that on the profile's `BrowserContext` as `downloads`, an
observable list of `Download` values kept current by those events, never
polled, with Arc's statuses: not started until Chromium has chosen the file,
in progress, paused, finished, failed for an interrupted download, cancelled.
Beside the list it has `events`, a stream per caller shaped as ADK's download
manager sends them: `initialized`, `create`, `update`, `failed`, `cancel` and
`paused`. A Little window's tray is built from it.
Opening, revealing, copying and trashing a file stay in the app, as in Arc. The
stub engine's pages have "Download a file" and "Download a file that fails",
which run for fifteen seconds and leave a small text file in a temporary folder.

## The Library

The sidebar's bottom row starts with the Library button, left of the Spaces.
While downloads run it carries a white disc with a blue arrow and one ring for
all of them, as Arc's does; its symbol is Ody's own. Hovering it shows Arc's
flyout with the four most recent items from the enabled sources. The newest is
at the bottom. Finished downloads show a Quick Look thumbnail or file icon,
name and age. A running download shows its own progress ring, "32.6/94.4 MB ·
1m 1s" and an ✕ that cancels it. Cancelled and failed downloads show
"Cancelled · from ‹site›" or "Failed to Download" without an icon. A finished one whose file is gone is left out, as in Arc. A
finished row drags out as a file.

Right-click or Control-click the Library button to choose which sources appear in
the flyout. Ody only includes captures saved to its Library and downloads started
in Ody, wherever the download is saved. Both sources start enabled. The selection
applies across windows and persists across launches.
Right-click a saved capture to copy the image, send it via iMessage or AirDrop,
or delete it. Captures saved with a full source URL also offer Open Source URL
and Copy Source URL. A capture that keeps an
[editable copy](../capture/README.md#editable-copies) also offers Edit Original
and Remove Editable Copy, here and in Media.

A click on the button, or Window ▸ View Downloads…, opens the Library over the
sidebar with the page still showing beside it; the menu item then reads Hide
Downloads. Its Downloads section is 417 pt wide, as Arc's. How the Library
comes in, and its Spaces section, are in
[Sidebar motion](../sidebar-motion/README.md).
The list merges every profile's downloads, newest first, under Today,
Yesterday, N days ago, 1 week ago and N weeks ago. A row has the thumbnail or
icon, the name and Arc's line under it: "‹Kind› from ‹site›" with Arc's type
words (Image, Disk Image, PDF, Video, Movie, Audio, Zip Archive, Archive) and
"Download" for the rest, "50.8/94.4 MB · 45s" with the ring while it runs,
"Opening… (24%)" once it is set to open, "Paused · from ‹site›", "Failed to
Download" and "Cancelled" greyed; nothing while the size is unknown. The site
is the registrable domain of the source URL: the site of the page the
download was started from while that page is open, so a file a page on
example.com links to on a CDN reads "from example.com", and the file's own
site once the page has gone or after a relaunch. A source that is a bare
address, such as 127.0.0.1, isn't named, as in Arc. What was cancelled, failed or lost its file before the
Library opened isn't listed; one that ends so while it shows stays until the
next time, as in Arc. "Search Downloads…" narrows the list by name, and Filter
opens "Filter Downloads…" with a chip per profile. An empty list reads
"Nothing here yet!".

A click on a finished row previews the file over the window, behind Arc's
black scrim at 70%: a panel 0.8 of the window less 50 pt each way, with 16 pt
continuous corners. An image shows as itself and anything else in Quick Look's
compact view, 16 pt in, over Arc's body: the file at a fifth of the panel,
blurred and scaled up seven times over black, so it takes the file's colours
in light and dark alike. Its 46 pt strip has close, previous and next, the name
and age, a menu with Send via iMessage, AirDrop and Show in Finder, and
"Open in ‹App›", on a system material, Ody's own: Arc's is unknown. A click on a running row makes
it open in its app when it finishes, as in Arc. A row's "…" button and its
context menu have Arc's items: Open ‹Kind›, Copy ‹Kind›, Show in Finder, Cancel
Download while it runs, Hide from Ody, and Move to Trash once it is finished;
‹Kind› falls back to the file's extension. A cancelled or failed row keeps the
first three disabled. Hide removes the row and Chromium's record and leaves the
file; Move to Trash removes all three. Copy puts the file on the pasteboard as
Finder does; what else Arc puts there is unknown. The flyout's rows have Arc's
shorter menus: Cancel Download for a running one; Copy, Send via iMessage,
AirDrop, Open in ‹App›, Show in Finder, Hide from Ody and Move to Trash for a
finished one; none for a cancelled or failed one. No pause, resume or retry
anywhere, as in Arc, though the engine can.

### History and Archive

The last rail item is one section with two sources, as in Zen 1.28b: the
pages the shown Space's Profile visited, or the tabs Ody closed. Filter has
"What to look through" with History and Closed tabs, one of them always
chosen. The rail reads History or Archive to match, and so do the search
prompt and the filter title. The choice is kept in `home.json` as
`historySource`, one for the app, across launches. It is History until
chosen. The section keeps Arc's saved name, `ArchivePage`.

Both sources share the search field and two more filter groups. "When was it
visited?" has Today, This Week and This Month, which are the last 1, 7 and
30 days as Zen counts them; a second click clears it. For Closed tabs the
heading reads "When was it closed?", Ody's own wording. "Sort by" has By
Date, grouped by day, By Site, grouped by host in name order with pages that
have no host under Other, and By Last Visited, one list with no headings.
"How was the tab closed?" and "Where was the tab?" show for Closed tabs
only, and keep what was chosen while History shows.

History comes from the engine's text search, newest first, with one row for
each address. The list asks for 100 rows and for 100 more each time its end
scrolls into view. It reads again each time the section opens, also when
the Library comes back before its closing motion has ended, when the shown
Space has another Profile, and when the search or the period changes; a
visit made while the list shows does not appear until then. A row shows the
title, the address and the time of the visit. A click, the Reopen button or
Reopen Page in its menu opens the address in a new tab in the shown Space
and leaves the Library. History only ever lists one Profile, and the tab
opens in the shown Space without link routing, so a visit never crosses to
another Profile. A visit and a closed tab stay different records: nothing
here writes to the engine's history.

Closed tabs are the Archive as before, from every Profile, with peek,
Restore and Delete. Changing the source closes an archived tab's peek in
every window, since the choice is the app's.
An Incognito window's Library has neither source.

View Archive… opens the section on Closed tabs and keeps that choice. It
reads Hide Archive only while Closed tabs shows. Clear Archive and View
History (⌘Y, `chrome://history/`, as in Arc) are unchanged.

Not built yet, since each needs Core work: By Most Visited, Zen's Date order
of one row per page per day, Forget This Page and Clear history, and a list
that follows visits as they happen. ⌘-click to open a visit behind is not
built either.

None of this has been seen in a running build. Both apps were built and
started from renamed copies; the Library is native, and the one tool allowed
for interaction here, Chrome DevTools MCP, cannot reach it.

## Quitting

Quitting with downloads running asks first, with Arc's words: "Downloads in
progress", "There are downloads in progress. Closing the application will
cancel them.", Close Ody on Return and Keep browsing on Esc. It comes after the
"Quit Ody?" warning when that is on and alone when it is off, and before any
page's "Leave site?". Arc draws its own panel over the key window; Ody's is a
sheet there. Closing a window never asks, and its downloads keep running. On
Close Ody, Chromium cancels the downloads and deletes their partial files, Ody's
own: Arc leaves the `.crdownload` file behind.

## Where files go

Settings ▸ Profiles has Arc's "Download location" for each profile: the folder,
Other… to choose one, and Ask every time. They are Chromium's
`download.default_directory`, `savefile.default_directory` and
`download.prompt_for_download` for the profile, read and set through Core and
ODK as ArcCore's preferences are. With Ask every time, Chromium shows its
Save panel as a sheet on the page's window; cancelling it leaves no row and no
file.

## In the source

The list, its text, the menus' commands and the Library's view state are
shared code in `ui/Sources/Ody/Features/Downloads` and `Features/Library`;
only what draws them or reaches AppKit sits in their `macOS` folders.

One downloads controller serves the application. It follows the regular and
the incognito context of every profile the sidebar records and the engine
still has: asking the engine for the downloads of a profile it lost would make
that profile anew. Reading the list loads every profile, so past downloads are
there from launch. As seen in Arc, an incognito context's downloads are listed
with the rest in every window, unmarked, until the context goes. A download
the engine hasn't placed yet has no row, as none shows in Arc for a Save sheet
that was cancelled.

The application subscribes once to each engine context's download events. The
controller and every Little window's tray read that one subscription; the
controller is told the list so far when it joins late and a tray never is. A
change to the recorded profiles is taken in before the next event or command
is applied, and the engine isn't asked for its profiles on every progress
update. An event still queued for a profile that was deleted opens nothing,
and one from an earlier subscription can't reach a profile added again under
the same identifier.

The menus are decided once for the Library row, the flyout row and the
preview, and a command is checked again against the download as it is when the
command arrives: a menu left open over a download that has since finished,
ended or gone does nothing it no longer offers. The flyout's four comes from
one limit.

Hide from Ody on a download's row stores no path for any download, as Arc's:
the row and Chromium's record go and nothing else is written. Hide from Ody on
a Media item stores the file's path in `hidden-media.json`, as Arc stores it in
its `IgnoredPaths.json`. Arc does that for a file downloaded in an incognito
window too, since its Media lists folders and can't tell. Ody's Media is fed by
the downloads, so it can, and keeping such a hide in memory is Ody's own.

Media keeps the identity of the incognito download that supplied a file.
Hiding that file in Media affects every window and lasts only while the
download remains in the private list. Hiding a regular file still updates
`hidden-media.json` without adding private paths. When the private download
leaves the list, its preview closes and a late Hide action cannot save its
path. Ody leaves existing entries in the file intact because they carry no
record of which browsing mode created them.

The Library's sections are saved by Arc's `HomePageID` names: `MediaPage`,
`DownloadsPage`, `SpacesPage` and `ArchivePage`. The section last shown is kept
as Arc's `StorableHome.json` keeps it, one for the app, across launches. It is
Downloads until a section is chosen, Ody's own: Arc's first value wasn't
traced.

Measurements and names behind the Library's views:

- The Library is 417 pt wide, or as wide as the section's page asks, up to the
  window less the 56 pt of the page card left showing, Arc's rule. How Arc
  moves the page between sections of different widths wasn't measured; the
  spring is Ody's own.
- The edge between the rail and the page is Arc's, in fixed colours whatever
  the theme: a glow that rises across the rail, a line, and a shade that runs
  into the page.
- Arc's rail icons are its own animations, drawn in two of the theme's
  colours: the outline in the strongest, at 70% until its page is chosen, and
  then the inside in the cutout colour. Ody's symbols take the same colours.
  The rail has its own window buttons, a little lower and further in than the
  header's, as measured in Arc.
- A rail item is Arc's `PageSidebarItemButtonStyle`: the label in the label
  colour, at 70% until its page is chosen, over a fill of the same colour at
  10% when chosen and 5% under the pointer, which draws in by 2 pt while
  pressed.
- A list's header is 56 pt, with a 36 pt rounded translucent search field
  beside a Filter toggle and no divider beneath. Downloads' filter panel
  replaces the list column in place. The Archive's replaces only the header,
  as in Arc, and the list stays beneath it and follows each chip at once. Its
  chips take their own height, and scroll on their own when the column is too
  short for them, so the list keeps its room. Done brings the search field
  back with the search and the chosen chips kept. A search or filter that
  matches nothing reads "No matching tabs", or "No matching pages" for
  History, which is Ody's own wording. The
  empty state's spacing is Ody's own. The Archive's filter layout has not
  been looked at in a running build.
- The Library button, as measured on Arc, is a filled archive box about 14 by
  16.5 pt in a 32 pt button, in the header's grey.
- Media finds screenshots by the system's capture attribute,
  `kMDItemIsScreenCapture`, and the `com.apple.screencapture` location, both
  named in Arc. Matching by file name also picks up CleanShot recordings.
- The preview is a borderless window of its own, as Arc's, the size of the
  browser window and above it. It takes the keyboard and never becomes main,
  so switching apps and back returns the keyboard to it and not to the page
  beneath. Its 16 pt corners are a titled window's on macOS 26, which keeps
  the dim inside the browser window's. Close Window closes the browser window
  beneath, preview and all; ⌘W closes the preview and the tab beneath stays.
- The preview's card has no shadow, as measured. Its file is Arc's
  `MediaPreviewView` and the body behind it Arc's `BlurredItemContent`. The
  enlarged blur takes no clicks, or it would catch those meant for the
  backdrop beyond the card. Quick Look's view is closed where SwiftUI
  dismantles it, which also covers a step from a file to an image.

## Not there yet

The download's flight into the Library button, the Library's other sections,
Arc's renaming of finished files, the shortcuts (⇧⌘J, ⇧⌘L) and anything for a
download Chromium holds as dangerous or insecure: as in Arc, such a download
stays in progress and only `chrome://downloads` can keep or discard it.
