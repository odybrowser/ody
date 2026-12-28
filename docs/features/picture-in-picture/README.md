# Picture-in-picture

Ody implementation notes. The [Chromium chapter](../../architecture/chromium/README.md)
shows where the stores, window owners and native views fit together.

A video keeps playing in a small floating window when its tab stops being
shown, and goes back into the page when the tab is shown again, as in Arc.
Chromium does the playing: its picture-in-picture session, its media session
and its one-video-at-a-time manager are untouched. Core replaces only the
window Chrome would draw, a views widget with Chrome's own controls, through
a hook Chromium already has. ArcCore replaces the same window the same way.
Media that plays out of sight with no such window has a mini player in the
sidebar.

## When it opens and closes

The app decides, with Arc's rule in Arc's order, each time the pages a window
shows change: another tab is selected, a new tab opens over it, the Space is
switched, a pane leaves a split. A page that moves between windows counts once
the move has settled.

Every pane of a split is shown, as in Arc, so moving the focus from one pane to
another changes nothing: a video stays in its pane and no mini player appears.
The split's pages leave together when another tab is selected. As seen in Arc,
only one of them is then asked for picture-in-picture, the focused pane's
first, and a video after it gets a mini player.

Ody's own, by the author's choice: a window that is minimized, or whose app is
hidden, shows nothing, so its playing page goes to picture-in-picture, and
comes back when the window is restored or Ody unhidden. The picture-in-picture
window stays up while Ody is hidden. Arc opens none in either case, and its
window hides with the app.

The app leaves a page's picture-in-picture alone when any of these holds:

1. the page's address is on the disallow list (Slack, Google Meet and
   Microsoft Teams, as Arc bundles it);
2. automatic picture-in-picture is switched off (`autoPipGloballyDisabled`,
   Arc's key, the switch in Settings ▸ Advanced);
3. the site's Automatic Picture-in-Picture setting is Block.

Otherwise the video should be in picture-in-picture when all of these hold:

1. the page's media session is active, which is what playing means here;
2. the media has sound and picture;
3. no window shows the page;
4. the tab is not muted;
5. the page is audible, or its site is one that may start silent (YouTube).

Ody also handles a YouTube video that has played muted from the start.
Chromium leaves that player out of the active media session. When the page
leaves view, Ody can ask the player directly if it is the only playing video,
is in the main frame and allows picture-in-picture. The video stays muted.
Muting the tab itself still prevents automatic picture-in-picture.

A page that records, which is one that captures the camera and the microphone
together, is asked for whenever no window shows it, as in Arc. When the answer differs from what the page has, the app
asks the engine to enter or to leave. The window is up within a tenth of a
second of leaving the tab and gone as fast on return.

The engine can still refuse. A clip that has ended, a paused video and one
that carries `disablepictureinpicture` all stay in their tabs.

A page's own request, as from a site's picture-in-picture button, lands in
the same window and follows the same rule afterwards. Chromium's automatic
picture-in-picture, which acts only for pages that register the media
session's enter action, is left as it is upstream.

## The window

One window for the app. It is Arc's as read from Arc 1.172.2 and 1.175.0:

- a non-activating panel with no title bar, floating above other windows, on
  every Space and beside full-screen windows, with a shadow and 6 pt corners;
- 320 pt wide at first, with the height from the video's own proportions,
  which resizing keeps; never smaller than 224×126, wider than 61.7 % of the
  screen or taller than the space between the menu bar and the Dock;
- dragged by the video, with resistance past the screens' edges;
- where it last closed, saved as `LastPiPPosition` in the JSON Arc writes: a
  corner of a screen with the window's size, or a frame of its own.

Let go slowly, the window stays where it is, or springs back to 10 pt inside
the screen it is on, clear of the menu bar and the Dock; it does the same
after a resize. Let go at more than 350 pt a second, it flies to the corner it
was thrown towards: the one whose direction from the pointer is closest to the
throw's, within 45°. A throw that points at no corner drifts on and springs
back to where a slow drag would end, and a throw never leaves its screen. The
next drag catches the window on its way. With Reduce Motion on nothing is
thrown. The rules are Arc 1.178.2's and the springs last as long as they were
seen to in Arc. The pointer's speed over its last 50 ms is Ody's own measure.

A corner follows the menu bar, the Dock and the screen's size, and goes to the
main screen when its own is gone. A frame comes back inside the screen it is
on. With nothing saved the window opens in the main screen's bottom right
corner.

A window with a frame of its own grows in from 85 % about its centre. One in a
corner slides in from that side of the screen, or from above or below when
another screen is there.

The controls show over a video dimmed by a third while the pointer is over
the window and has moved 3 pt or more in the last 3 s. Three sit in the
corners:

| Control | Place | What it does |
| --- | --- | --- |
| Back to Tab | top left | Selects the video's tab in its window, which comes to the front with Ody, restored if it was minimized; the video plays on there |
| Minimize | top right, first | Ends picture-in-picture and leaves the video playing in its tab, with a mini player in the sidebar. The window opens again only after the page was shown and left |
| Close | top right, last | Ends picture-in-picture and pauses the video; the selection stays |

They are 28 pt tall and 16 pt in from the corners, Minimize 8 pt from Close.
Back to Tab is an icon until the window is 400 pt wide and carries its label
from there. Minimize and Close lose their labels under 280 pt, where the
inset drops to 12 pt. These are Arc's measurements. The button under the
pointer brightens, and Back to Tab's arrow grows by two fifths toward the
corner it points at, as measured on a recording of Arc. Back to Tab and
Minimize have tooltips in Arc's neutral colours for this window, dark grey
on a dark appearance and white on a light one, not the Space's. A double click on the video is Back to Tab.

The playback controls are Arc 1.175.0's, read from its binary and measured
live:

| Control | Place | What it does |
| --- | --- | --- |
| Skip back, skip ahead | either side of the centre | Seeks 15 s from where the window's clock stands, kept inside the media. Not under 280 pt of width |
| Play or pause | centre | Resumes or suspends the page's media session. Its glyph follows the engine's playback state, never the press |
| Scrubber | along the bottom, 16 pt in (12 under 280 pt) | A press seeks to its point, and every step of a drag seeks again |

A drag on the scrubber slows down as the pointer rises above where it went
down: half the speed from 30 pt up, then a quarter, an eighth and a sixteenth,
60 pt apart. While it lasts the corner controls and the centre give way to a
label, "Drag upwards to seek precisely" and then "Seeking at 2× precision"
and so on, and the media plays on. Every seek goes to the engine in whole
seconds, as Arc's `seekTo:`: the page's own `seekto` handler takes it, or
every player of a page without one seeks.

The window keeps Arc's clock. It reads the media's position from the engine
when it opens and every half second while the media plays, so the scrubber's
fill moves in steps. Opening the window plays the media, so a paused video
that enters picture-in-picture starts. At its end the video goes back to its
start and waits.

The centre and the scrubber show only where Chromium would show its own play
button, which a stream and a live video without the page's play and pause
handlers don't get. Arc's site attributes take controls away for the window's
life: Twitch has no play button, skips or scrubber; Spotify and Netflix no
skips or scrubber; Google Meet no Close. Whether Arc hides Close or disables
it is unknown; Ody hides it.

Left out by the author's choice: the site's name Arc 1.175 draws at the top
of the controls, and the keys Arc's window takes (←, →, Space).

## The mini player

A card above the sidebar's dock for a page that plays out of sight, as Arc's.
The list is the app's: every window shows the same cards in every Space, an
incognito window those of incognito pages only. It holds five and drops the
oldest.

A page gets a card when a window stops showing it while its media session is
active, its media is audio or audio and video, and its tab is not muted. The
card stays through a pause, the media's end and a navigation. It goes when a
window shows the page, when the tab closes and with its ✕, which leaves the
media playing; the next time the playing page is left brings it back. Media
that starts in a tab already out of sight gets none. A page whose
picture-in-picture is open, or was closed with Close, shows no card; Minimize
brings it up.

A page that records gets a card of its own kind whenever a window stops
showing it, whatever it plays, and the card stays when the capture stops. It
holds the favicon, a microphone and a camera. Each button runs the page's own
handler (`togglemicrophone`, `togglecamera`) and leaves the device alone, and
it shows what the page declares through its media session: struck through
once the page says the device is off, dimmed and inert where the page handles
no toggle. A page that captures only one of the two gets no such card, as in
Arc. Arc switches this card with a remote flag, on at the time of writing; Ody
reads the user default `mediaTrayForRecordingTabsEnabled`, on unless set.

At rest the newest card shows one 33 pt row with the others' edges behind it,
7 pt apart and 10 pt narrower each. Under the pointer every card opens to
66 pt, the oldest on top, 5 pt apart:

| Control | What it does |
| --- | --- |
| Title | The tab's title; it, the favicon and the card itself go back to the tab |
| Open Picture in Picture | For media with a picture, on sites picture-in-picture allows: opens the window again |
| Close Mini Player | Takes the card away and leaves the media playing |
| Previous, Next | The page's own track handlers; dimmed where it has none |
| Play, Pause | Resumes or suspends the page's media session |
| Volume | Opens a slider under the controls that sets the media's own volume in tenths, as the page's script would; on a muted tab it unmutes the tab |

The measurements, the colours (the Space's `backgroundExtra` under Arc's
glyph ink) and the spring are Arc's. A card comes and goes with no animation,
as Arc's.

While a music site plays, notes rise from behind its favicon on the card at
rest and fade above the card's edge, as Arc's: Bandcamp, Apple Music, YouTube
Music, NTS, Pandora, SoundCloud, Spotify, Tidal and their subdomains. They
stop under the pointer, on a pause and with Reduce Motion. The emitter's
values are Arc's; the two note drawings are Ody's own.

A title too long for its card can scroll: still for 3 s after the card opens,
then leftward without a stop, round again after a 32 pt gap, 20 s a round,
its ends faded. Arc keeps this behind a remote flag that was off at the time
of writing, so it was read from Arc's binary and not seen in Arc. Ody reads
the user default `miniPlayerMarqueeTitleEnabled`, off unless set; the title
is cut short with an ellipsis otherwise. Starting the 3 s again at each
opening is Ody's reading of Arc's code.

## Layers

| Layer | Holds |
| --- | --- |
| UI | The rule, the session states (Arc's names), the floating panel, its controls and their clock (Arc's `ObservablePlayer`); the mini players' list, their rule and their cards |
| ODK | `MediaSession` on the page: its observable state (status, kind, track actions, the page's own mute and volume), request and exit with or without a pause, play, pause, the track calls, the volume, the seek and the position, what a call's page declares of its microphone and camera and their toggles; the page's `isAudible` and `isRecording`, and its picture-in-picture events with the engine's video view, playback state and play button |
| Core | The `VideoOverlayWindow` Chromium is given for a page's video: a view that draws the video's surface through a compositor of its own, and show, hide, close and resolution as page events; request and exit through the page's media session and Chrome's picture-in-picture manager. The session's state, with every change reported, and its controls: resume and suspend, the track actions, the volume, the seek, the toggles. The position Chromium last reported, carried on to the moment it is read. Chromium's playback state and play button calls on the window, as page events |
| Chromium | The window needs nothing: `ContentBrowserClient::CreateWindowForVideoPictureInPicture` is overridden in the client Core returns. One patch for the volume, which upstream has no call for: `MediaSession::SetVolume` asks every player of the page to set its element's volume, and `WebContentsObserver::MediaVolumeChanged` reports a player's volume, beside upstream's calls for mute. ArcCore adds the same pair |

The view gives its compositor its size in points as the size in pixels, as
ArcCore's does.

In the UI, the rule (`MediaTargeting`), the site configuration, the session
states and the mini players' tray are the five files of `Features/Media/`.
They build as the target `OdyMedia`, which depends on `OdyIdentity` for
`PageID` and on nothing else of Ody. `PictureInPicture`, the windows, the
players and the controls are in `Features/Media/macOS/` and build into
`Ody`.

The stub engine's pages have a "Play a video" link; a playing page's
picture-in-picture shows a placeholder view over a one-minute clock that
loops. A stub page that captures the camera and microphone declares both and
handles their toggles.

Not done yet: the per-site snooze, a refreshed site configuration, pinch and
two-finger gestures, the window's keys, Document Picture-in-Picture and Google
Meet with its meeting controls. Of the mini player: the notes on a Favorite's tile.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Media views and native code

From `MediaControlsFeature/MediaControlsView.swift`, now `Features/Media/macOS/MediaControlsView.swift`.

- **`MediaControlsView`**: Arc's `MediaControlsView` as its binary lays it out and as measured live (arc-mini-player.md §2, §6): the mini players of the pages that play out of sight, above the dock. At rest the newest shows its controls with the others' edges behind it; under the pointer each opens to its title and controls, one over the other. A mini player comes and goes with no animation.
- **`MiniPlayerView`**: Arc's `MiniPlayerView` for a page's audio or video: the tab's title, Open Picture in Picture and Close Mini Player over its favicon, the session's track and play controls and its volume, whose drawer holds a slider. The title, the favicon and the rows themselves go back to the tab. A page that records has its microphone and camera instead, as its session declares them (arc-mini-player-extras-live.md §A).
- **`MiniPlayerView.body`**, at `.offset(y: showsVolume ? -33 : 0)`: The controls rise off the slider as the card grows over it.
- **`MiniPlayerView.body`**, at `.overlay(alignment: .top) {`: As seen in Arc: the title rides the card's top edge and fades over the controls while the card is short.
- **`MiniPlayerView.body`**, at `.background(palette.backgroundExtra.color, in: RoundedRectangle(cornerRadius: 8, sty …`: No clip: a music site's notes rise past the card's top edge, as Arc's.
- **`MiniPlayerView.shouldAnimateMusicalIcon`**: Arc's `shouldAnimateMusicalIcon`: its music hosts and their subdomains.
- **`MiniPlayerView.volumeSymbol`**: As seen in Arc: struck through for a muted tab, bare where the page muted its media, else one wave to three.
- **`MiniPlayerButton`**: Arc's glyphs and title take its `PlaybackControlForeground`: white at 66 % on a dark scheme, black at 50 % on a light one, and a third of that where the page doesn't take the action, which has no tooltip.
- **`MiniPlayerHoverFill`**: As measured on Arc's recording: a 24 pt square with 6 pt corners behind the favicon or the glyph under the pointer.
- **`VolumeSlider`**: As seen in Arc, whose slider gave the page tenths only.

From `PictureInPicture/ObservablePlayer.swift`, now `Features/Media/macOS/ObservablePlayer.swift`.

- **`ObservablePlayer`**: Arc's `ObservablePlayer` behind its picture-in-picture controls (arc-picture-in-picture-controls-static.md §1–§4): `playing` follows the engine alone, the time is read from it every half second while it plays, and every seek goes to it in whole seconds.
- **`ObservablePlayer.showPlaybackControls`**: The engine's rule for a play button, which a stream or a live video doesn't pass.
- **`ObservablePlayer.scrubSpeed`**: The tier of a scrubber drag under way, as Arc's `scrubSpeed`.
- **`ObservablePlayer.init`**, at `session.play()`: As Arc's, whose init ends with play: a paused video that enters picture-in-picture plays.
- **`ObservablePlayer.beginScrubbing`**: A scrubber drag stops the clock without pausing the media, as Arc's. Returns whether it was running, for `endScrubbing`.

From `PictureInPictureWindow.swift`, now `Features/Media/macOS/PictureInPictureContentView.swift`.

- **`PictureInPictureWindow`**: Arc's video picture-in-picture window as read from its binary (arc-picture-in-picture-static.md §8): a non-activating resizable panel with no title bar, floating on every Space and beside full-screen windows, with 6 pt corners, at least 224×126, 320 pt wide at first, the video's aspect ratio kept, and dragged from its content. It opens where it last closed, the first time in the bottom right corner.
- **`PictureInPictureWindow.init`**, at `panel.canHide = false`: Ody's own by the author's choice: the video stays up while Ody is hidden, where Arc's goes with the app.
- **`PictureInPictureWindow.fittedFrame`**: Keeps the position's width, and its corner or top left, and takes the height from the video.
- **`PictureInPictureContentView`**: The video under Arc's controls as measured live (arc-picture-in-picture-live-controls.md §3–§4, arc-picture-in-picture-controls-live.md): Back to Tab top left, Minimize and Close top right, 28 pt tall and 16 pt in, 12 pt under 280 pt of width, where Minimize and Close lose their labels; from 400 pt Back to Tab has one. With the playback controls they show over a video dimmed by a third while the pointer is over the window and moved 3 pt or more in the last 3 s. The button under the pointer brightens, and Back to Tab's arrow grows. A double click goes back to the tab. By the author's choice the site's name Arc 1.175 draws at the top isn't here, nor the keys Arc's window takes.
- **`PictureInPictureContentView.image`**: The button keeps the arrow's place and the view above it draws it, so it can grow.
- **`PictureInPictureContentView.init`**, at `addTrackingArea(`: Enter and exit during a drag too: Arc's controls go when a scrubber drag leaves the window.
- **`PictureInPictureContentView.show`**: The site's attributes hold for the window's life, as Arc's.
- **`PictureInPictureContentView.observeScrubbing`**: The corner buttons leave while the scrubber is dragged, as Arc's.
- **`PictureInPictureContentView.button`**: Arc's buttons carry no accessibility labels; Ody's do.
- **`GrowingGlyphView`**: Back to Tab's arrow as measured on a 120 fps recording of Arc 1.175.0: under the pointer it grows to 1.4 times toward the corner it points at, about a point near its tail, and settles within 0.15 s. The spring is the one Arc's other picture-in-picture buttons use.

From `PictureInPicture/PlayControls.swift`, now `Features/Media/macOS/PlayControls.swift`.

- **`PIPSizeClass`**: Arc's `PIPSizeClass`, from the window's width.
- **`PlaybackControls`**: The playback half of Arc's picture-in-picture `Controls`: skip back, play or pause and skip ahead at the centre, the scrubber along the bottom, and the precision label that takes the centre while the scrubber is dragged. The values are Arc 1.175.0's (arc-picture-in-picture-controls-static.md, arc-picture-in-picture-controls-live.md).
- **`PlayButton`**: The glyph follows the engine's state and never the press, as Arc's.
- **`SkipButton`**: Arc's `AnimatedSkipButton` as it shows live: no turn on a press, larger and fully opaque under the pointer. Arc draws its own arrow; the system's is its match.
- **`BasicScrubber`**: Arc's `BasicScrubber`: a press seeks to its point and every step of a drag seeks again, slower by a power of two for each 60 pt the pointer is above where it went down.

From `PictureInPicture.swift`, which is gone. Its members are in `Features/Media/macOS/PictureInPicture.swift`, `Features/Media/PictureInPictureConfiguration.swift`.

- **`PictureInPicture`**: Arc's video picture-in-picture, one for the app as the engine shows one video at a time: the rule that asks for it when a window stops presenting a playing page and ends it when one presents the page again (arc-picture-in-picture-static.md §5), and the window the engine's video view goes in. As Arc's `MediaControlsDataStore`, it also keeps the pages with a mini player (arc-mini-player.md).
- **`PictureInPicture.SessionState`**: Arc's `PIPSessionState`. Ody reaches the pending, active, hidden, user-requested and failed ones so far.
- **`PictureInPicture.MediaControlsType`**: Arc's `MediaControlsType`.
- **`PictureInPicture.MediaControl`**: A page's mini player. Its kind is the one it came up with, as Arc's.
- **`PictureInPicture.isOnScreen`**: Ody's own by the author's choice: a window that is minimized, or whose app is hidden, presents nothing, so its playing page goes to picture-in-picture. Arc's rule answers nothing while its app is hidden and has no hook for a minimized window (arc-picture-in-picture-hide-static.md §1–§2).
- **`PictureInPicture.presentationChanged`**: A window presents `page` or stopped presenting it. Answered once the change has settled: a page moving between windows is presented by neither for a moment. As seen in Arc when a split's videos leave together: the first named, the focused pane's, gets picture-in-picture, and one after it only a mini player.
- **`PictureInPicture..show`**, at `if session.state == .pendingHidden, let page = page(pageID) {`: The page was shown again while the engine was still entering, when there was nothing to exit.
- **`PictureInPicture.update`**: As Arc's visibility update: its `pictureInPictureEffect`, the rule's answer against what the page has, then its `mediaControlsEffect`. True when the engine took a request for picture-in-picture, made only when `requesting`.
- **`PictureInPicture.update`**, at `guard isPresented == unpresentedPageIDs.contains(page.id) else { return false }`: As Arc's updates, which name a page only as it stops or starts being shown: one left out of sight, as by Minimize under a minimized window, isn't asked again while Ody hides around it.
- **`PictureInPicture.mediaControlsType`**: Arc's decision in `mediaControlsEffect`, in its order: a page that records is asked first, whatever it plays.
- **`PictureInPicture.visibleMediaControls`**: As Arc's `visibleMediaControls`, a page with picture-in-picture under way, or closed by the user, has none; and as its windows take them, an incognito window shows its kind's and the others the rest.
- **`PictureInPicture.canOpenPictureInPicture`**: As Arc's `isBackToPIPButtonEnabled`.
- **`PictureInPicture.openPictureInPicture`**: The mini player's Open Picture in Picture.
- **`PictureInPicture.closeMediaControls`**: The mini player's close: the page plays on, with no mini player until a window has presented it again.
- **`PictureInPicture.toggleMuted`**: As Arc's `toggleMuteStatusRequested`: the tab's own mute, in the window that holds it.
- **`PictureInPicture.showTab`**: As the mini player's Back to Tab, and the picture-in-picture window's.
- **`PictureInPicture.canAutoManage`**: Arc's `canAutoManagePictureInPicture`, in its order: the disallow list, the setting, the site's Automatic Picture-in-Picture setting. Arc leaves the page's picture-in-picture alone otherwise.
- **`PictureInPicture.shouldShow`**: Arc's `shouldShowPictureInPicture`, in its order.
- **`PictureInPicture.backToTab`**: As Arc's Back to Tab: the source tab is selected in its window, which comes to the front with the app, and the page plays on there.
- **`PictureInPicture.minimize`**: As Arc's Minimize: the page plays on where it is, and the rule asks again only once it was presented.
- **`PictureInPicture.close`**: As Arc's Close: the video pauses, and the selection stays where it is.
- **`PictureInPicture.exit`**: The engine's `hide` follows and takes the window down. A request the engine hasn't entered yet can't be ended; its state stays, and its `show` ends it.
- **`AutomaticPictureInPicture`**: Arc's key, stored the same way: absent means on.
- **`PictureInPictureConfiguration`**: Arc's `WebContentBehaviorConfiguration` for picture-in-picture, in its shape and with what Arc 1.175.0 bundles. Arc refreshes it from its server; Ody's is fixed.
- **`PictureInPictureConfiguration.CustomAttribute`**: Arc's `PIPCustomAttribute`.

### Media rules

From `MediaControlsFeature/MediaControlsFlags.swift`, now `Features/Media/MediaControlsFlags.swift`.

- **`MediaControlsFlags`**: Arc's remote flags for the mini player, as user defaults under Arc's names. Each default is what Arc 1.175.0 had on the author's Mac: the recording tabs' mini player on, the scrolling title off.
