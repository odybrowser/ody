# Engine stub decisions

Ody implementation notes. `ODKStub` is the engine without a web engine: its
pages are placeholders, and UI work and the
[runtime's rehearsal](../window-runtime/README.md#exercising-it) run on it
without a Chromium build. `StubPage` is one placeholder page and
`StubBrowserApplication` is the application and its contexts.

Briefs 09–13 changed how both answer a leave check and how long a page lives,
and their sources carry no comments since. What stood beside their members is
kept here, by member name, in source order. It was moved out of the files named
in each heading on December 25, 2026 with its wording unchanged. "As the
engine" and "as Chromium's" name the behavior of the live engine an entry
stands for, "as Arc" an Arc observation, and "the stub's own" a choice with
nothing to mirror. An entry with "at" belongs to the statement quoted after it
inside that member.

## Leaving and closing

`askToLeave(windowIDs:)` asks the pages of each window in the order they
arrived there, one "Leave site?" at a time, and marks the window as leaving
once all of them agreed. The pages are the ones the window holds when its turn
comes: a page that arrives later is not asked by that call, which is also how
Core's `WindowBrowser::AskToLeave` behaves, so the
[quit](../window-runtime/README.md#quitting) and a
[window's close](../window-runtime/README.md#closing-a-window) compare the
pages they asked with the pages that exist before anything ends. A window
already marked is skipped until `cancelLeave(windowIDs:)` or its close clears
the mark. `terminate()` answers AppKit and asks no page.

`StubControls` counts the checks, the cancelled ones and the closes, and can
hold page creations, arm a page to ask before closing, have a page open one
that asks too, refuse moves, and hold and deliver restore batches. It is
reached only through the rehearsal's `engine` step.

## Restore batches

A `StubBrowser` sends an empty `restoredPages` batch as it is made: the stub
keeps no session. With `ODY_STUB_RESTORE=hold`, or after the `holdRestores`
control, a new browser sends nothing and `StubRestores` keeps it until the
`deliverRestore` control names its window and profile and the session IDs to
send. Each ID becomes a page at `https://restored.stub/<id>` with that last
session ID; an empty list sends the empty batch. A window can be sent a second
batch. The [session matching rehearsal](../storage/README.md#matching-restored-pages)
uses this for delayed, empty, repeated and wrong-profile results.

## Stub browser

`odk/Sources/ODKStub/StubBrowser.swift`, moved out of `StubExtensions.swift` on
December 26, 2026 when the browser gained its restore batches.

- **`init`**, at `continuation.yield(.restoredPages([]))`: The stub keeps no session.
- **`showExtensionMenu`**: A short stand-in for Chrome's extension menu.

## Stub extensions

`odk/Sources/ODKStub/StubExtensions.swift`

- **`StubExtensions`**: Extensions without an engine: a small catalog the stub page installs from, one of them installed from the start.
- **`install`**: Pinned, as Arc pins a new install.

## Stub page

`odk/Sources/ODKStub/StubPage.swift`

- **`saysMicrophoneOff`**: What the page says of its devices, as a call's page that handles the toggles.
- **`isPlayingVideo`**: A video with sound, playing: what the engine's media session reports as active audio and video.
- **`popupWindowIDs`**: The windows whose browser is a popup, as the engine knows a browser's type.
- **`asksBeforeClosing`**: A `beforeunload` handler that wants to stay, as a page with unsaved changes.
- **`consumesShortcuts`**: Stands for a page whose key handler cancels every key: it takes a shortcut the menu would get after it.
- **`videoTime`**: Where the looping video was at `videoMoved`: its last start, pause or seek.
- **`hostingView`**, at `let types: [KeyEventType] = event.characters?.isEmpty == false ? [.rawKe…`: As the engine: a consumed key down, then its char when the key types something.
- **`Arrival`**: The engine's tab strips: a page goes to the end of its window's on creation and on each move.
- **`sharedPage`**: A share as a page's `getDisplayMedia` with `preferCurrentTab` makes it: every page may take it.
- **`find`**: As the engine's find, over what the stub page shows of itself: a new query activates its first match, the same one steps through them.
- **`selectTitle`**: Stands for the user selecting the page's title.
- **`zoomFactors`**: As Chromium's host zoom map: a level per host, which every page of the host follows; 100 % is no entry.
- **`print`**: A placeholder for the engine's print preview: a sheet-sized view whose Cancel closes it, as the preview's does.
- **`activate`**: As Chromium's tab strip: one active page per window, and only it shows its permission request.
- **`claim`**: A created browser's pages become the claiming window's, as its tab strip does.
- **`makeThumbnail`**: The page's view as it is drawn, in its display's colours at a pixel a point, as the engine's is; nothing while it loads or unobserved. The engine's moments: after a load, as the page leaves its window, on request.
- **`requestPictureInPicture`**: As the engine: one controller for the page's life, shown and hidden as picture-in-picture starts and ends, and a paused video may enter too.
- **`contextMenu`**: A short stand-in for the engine's page menu: the items the app's own parts answer.
- **`addExtension`**: As the Chrome Web Store's Add button: the engine asks through the page before it installs.
- **`alertLater`**: As Chrome and Arc: an alert from a hidden page returns at once and its panel waits for the page to be shown.
- **`leaveDialogs`**: Chromium shows `beforeunload` dialogs app-modally: one at a time across pages, each bringing its tab forward.
- **`activePages`**: As Chromium's request manager: one request shown per page at a time, the rest queued; a site's answer is kept in its settings, by host and across profiles.
- **`toggleCapture`**: As a page's `getUserMedia`: capture starts once the host may use both.
- **`closePermissionRequest`**: The request stays queued and is asked again when the page is active.
- **`finishLoading`**: A host ending in `.invalid` fails to load, as a site that can't be reached does; one starting with `orange.` paints an orange page.
- **`icon`**: None for an address without a host, as a page with no icon has in Chromium.
- **`keyDown`**: As the engine, which offers a key its page left alone to the main menu; AppKit offers it only a shortcut.

## Stub browser application

`odk/Sources/ODKStub/StubBrowserApplication.swift`

- **`StubBrowserApplication`**: An engine without a web engine: pages are placeholders. UI work runs on it without a Chromium build.
- **`profiles`**: What Chromium's profile storage is to the live engine: the stub's profiles and names, kept across launches.
- **`init`**: An incognito context, on its profile's preferences and extensions. Its downloads are its own, and the stub keeps them listed after its windows have closed, where the engine drops them.
- **`makeCreatedBrowser`**: As the engine's popup for a Little window's page: a browser of its own, in a window of its own until one claims it.
- **`mostVisitedSites`**: The stub's own: the ten pages of its history visited most, the latest first among equals.
- **`siteEngagementScores`**: The stub's own: Chromium's 1.5 points for a visit, up to its 100, by origin. An incognito context reads its profile's, as Chromium's does.
- **`importData`**, at `let isSafari = source.browser == .safari`: No history or form entry is read. A missing file fails as the engine's importer would, and so does a file of Safari's that macOS keeps from the app.
- **`importPasswords`**, at `guard !isIncognito else { return .profileUnavailable }`: Nothing is stored. The answer is the engine importer's, by its limits and the column names it knows.
- **`csvRows`**: A quoted field keeps its commas and line breaks, and a doubled quote in one is a quote.
- **`searchEngines`**: As a profile Arc makes: its popular site searches from the start.
- **`StubAutocomplete`**: What you typed, some remembered pages and one suggestion, in Chromium's order: the first 8 as its combined result, all of them as the providers' own.
