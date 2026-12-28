# Services

Get suggestions, preferences, downloads and extensions from a
[BrowserContext](../browser/README.md#browsercontext). Get playback controls
and developer tools from a [Page](../page/README.md). All six services are
observable and run on the main actor.

## Autocomplete

[Autocomplete][autocomplete] answers one query at a time. Keep the same
instance as the user edits the [command bar](../../features/command-bar/README.md).

```swift
let suggestions = context.makeAutocomplete()
suggestions.start(AutocompleteInput(text: "map", startsFresh: true))
suggestions.start(AutocompleteInput(text: "maps"))
```

Each `start(_:)` replaces the running query. The cursor defaults to the end
of the text, measured in UTF-16 code units. Use `startsFresh` for the first
query of a session.

Read `input` to see which query the current results answer. It stays `nil`
until the first answer. `matches` contains up to eight ranked results.
`additionalMatches` exposes individual providers’ results and can overlap
with the ranked list. `isDone` indicates that every provider has answered
that input. Call `stop()` to stop the query.

## BrowserContextPreferences

[Preferences][preferences] reflect the profile’s engine settings. A live
write takes effect in the observable properties when the engine reports
the change. A settings page can also change them.

```swift
let preferences = context.preferences
preferences.asksWhereToSaveDownloads = true
```

A profile's normal and incognito contexts return the same `preferences` and
`extensions` objects in both adapters. Core gives a profile one preferences
delegate, so a second wrapper would take the delegate from the first and
leave it stale. `downloads` and `makeAutocomplete()` stay per context.

Until preferences load, `downloadDirectory` is `nil` and `searchEngines`
is empty. To change search providers, choose an existing engine with
`setDefaultSearchEngine(_:)`. Calling `addSearchEngine(_:)` with a keyword
already in use leaves the original engine in place.

## Downloads

[Downloads][downloads] tracks transfers for one context. Use
`context.downloads.items` for an oldest-first list. An empty list can
mean the engine is still loading history. Each reader of `events` gets a
separate stream. Use `.initialized` as the full snapshot once history is
available. [Chromium can report new transfers][early] before that snapshot,
so handle early events without counting the same download twice.

```swift
func cancel(_ id: Download.ID)
func remove(_ id: Download.ID)
```

- `cancel(_:)` stops a transfer and discards the partial file.
- `remove(_:)` forgets the record, cancelling a running transfer first. A
  completed file remains on disk. Trashing it is a separate app action.

On `.cancel(download, shouldRemove: true)`, remove the record from the
displayed history. See [Downloads in Ody](../../features/downloads/README.md).

## Extensions

[Extensions][extensions] manages the installed extensions in a profile.
`context.extensions.items` is empty until the extension system is ready,
then lists extensions by name.

```swift
func setEnabled(_ enabled: Bool, id: BrowserExtension.ID)
func uninstall(_ id: BrowserExtension.ID)
```

`uninstall(_:)` removes the extension without prompting. Ask for any
required confirmation before calling it. For a toolbar button, use
`browser.runExtensionAction(_:)` on the [window’s browser](../browser/README.md#browser).
The extension may open a popup, handle the click or show a side panel.
See [Extensions in Ody](../../features/extensions/README.md).

## MediaSession

[MediaSession][media] controls playback for one page. Observe
`page.mediaSession.state`, which is `nil` without a session. Read `position`
on demand. It is unobserved and can be `nil` even with an active session.

```swift
@discardableResult func requestPictureInPicture() -> Bool
@discardableResult func exitPictureInPicture(pausing: Bool) -> Bool
```

The app checks whether media is playing. Entry returns `false` if the page
already has a picture-in-picture video or lacks an eligible session. After
acceptance, follow `.pictureInPicture` events on the page for the actual
transition. Exit returns `false` when there is no video to take out of
picture-in-picture. See [Picture-in-picture](../../features/picture-in-picture/README.md).

## PageDevTools

[PageDevTools][devtools] controls the engine’s inspector for one page.

```swift
page.devTools.inspect()
```

`inspect()` opens the element picker. `setOpen(true)` opens Elements and
`setOpen(false)` closes the tools. `toggleConsole()` closes them when
Console is already showing and opens Console otherwise.

Observe `display` for the dock position or `.undocked`. It is `nil` while
closed. Host the available `view` and call `focus()` only after placing it
in a window. See the [developer toolbar][toolbar] for the caller.

[autocomplete]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Autocomplete.swift
[preferences]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Preferences.swift
[early]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODKLive/ChromiumDownloads.swift#L27-L43
[downloads]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Downloads.swift
[extensions]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Extensions.swift
[media]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODK/Media.swift
[devtools]: https://github.com/odybrowser/ody/blob/36c49aafb945f9b9cf6add4b524675eda47a73d6/odk/Sources/ODK/Page.swift#L264-L285
[toolbar]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Developer/macOS/DeveloperToolbar.swift
