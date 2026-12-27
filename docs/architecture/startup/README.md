# Startup and shutdown

Ody’s two executables share the same UI and supply different engines.
To see what runs before the first window appears, start at the executable’s
`main.swift` and follow the engine’s ready callback.

## What the build chooses

| Run from the repository root | Entry point | Engine |
| --- | --- | --- |
| `scripts/run.sh --stub` | [OdyStub][stub] | `StubBrowserApplication` draws placeholder pages. |
| `scripts/run.sh` | [OdyLive][live] | `ChromiumBrowserApplication` starts the bundled Chromium framework. |

The [UI package][ui] links each executable to the shared `Ody` library
and one adapter. The [ODK package][odk] gives both adapters the same
Swift protocols. Only the live adapter imports [Core](../core/README.mdx).

**Linking and running are separate steps.** The linker can use
`Chromium Framework.tbd` to resolve the live app’s symbols without a
Chromium checkout. At launch macOS needs the actual framework before
`main.swift` runs. If the loader reports a missing framework or symbol,
check the [bundle and build instructions][build] first. Changing
`ODY_ENGINE` cannot switch the adapter inside an existing bundle.

## Follow the ready callback

Both entry points call [AppEngine.run][app-engine]. It selects the data
directory and gives it to the executable’s factory. From here the UI
works with [BrowserApplication](../../reference/browser/README.md#browserapplication).

```swift
let engine = make(dataDirectory)
exit(
    engine.run {
        let opened = ApplicationLaunch.open(engine: engine, recovery: recovery)
        guard let app = opened.app else { ApplicationLaunch.refuse(opened.launch) }
        ApplicationDelegate.start(app: app, launch: opened.launch, incognitoDisabled: incognitoDisabled)
    })
```

Both executables follow this one launch path. The former candidate switches
are gone. `sidebar.json` and `windows.json` survive as inputs to the
[legacy importer](../../features/storage/README.md#importing-the-legacy-files).

The closure is the point at which the app can start using the engine.

- **Live.** [ChromiumBrowserApplication][live-engine] calls `ODYCoreMain`.
  In [engine.mm][main], the browser process initializes its runner,
  invokes the ready callback, then enters the run loop. An early exit
  during initialization can return a status before the callback runs.
- **Stub.** [StubBrowserApplication][stub-engine] calls the closure and
  enters `NSApplication.run()`. It needs no Chromium process.

## Who opens the first window?

[ApplicationLaunch][launch] opens the storage before any window exists. A
launch that cannot open it ends with an alert. [ApplicationDelegate.start][delegate]
then retains the delegate, installs the menu and connects AppKit to the
application scope. Three things have to come together to restore a window.

1. **The app loads its records.** [BrowserStorage][store] opens the selected
   generation with an application database and one database per regular
   context. With no selection or stored generation it creates fresh data
   or imports legacy files once. A missing selection over existing
   generations stops launch. A missing profile or unreadable context can
   be set aside without overwriting it. See [storage](../../features/storage/README.md#launch).
2. **AppKit asks for windows by ID.** The delegate queues early requests.
   It sets the engine’s session restoration preference before opening
   windows. In `finishLaunching()` it matches queued IDs to saved records
   and opens a window if none came back.
3. **The engine supplies pages.** A [Browser](../../reference/browser/README.md#browserevent)
   reports restored pages for a window and context. The UI matches each
   previous session ID to a content through its stored session link. Once the app has opened its windows,
   `finishedRestoringWindows()` lets the engine clean up unclaimed windows.

A missing sidebar item and a missing navigation history therefore have
different places to investigate. Start with the [saved records](../../features/saved-state/README.md)
for the item and the browser’s restore batch for its history.

## When quit can still be cancelled

`applicationShouldTerminate` returns `.terminateLater` and hands the attempt
to the [quit coordinator](../../features/window-runtime/README.md#quitting),
one attempt at a time. It first checks for running downloads, flushes the
stores, then asks the engine to run the windows’ unload checks. A refusal, or a save that fails and is not retried, cancels
the quit while pages are still present.

After approval, the app archives Peeks and flushes again. If that write
fails and the user keeps browsing, `cancelLeave(windowIDs:)` takes the
approval back. Otherwise the app freezes its storage, the engine saves its
sessions and the app calls `engine.terminate()`. The live adapter replies to AppKit
after the engine’s quit callback fires. The stub replies directly.

## Platform boundary

Both products target macOS. The stub still relies on AppKit, including
`NSWindow` in the engine interface and `NSView` on a page. A proposed
Windows UI would need its own startup and page hosts. Shared feature rules compile without AppKit. For example,
the Space creation draft, [SpaceCreation][creation],
and its [SpaceStyleEditor][style] build into `OdyApplication`, and the
colour conversion they need sits behind a protocol that `macOS/` answers.

Continue to [UI ownership](../ui/README.mdx) or find a type in the
[primitives guide](../../primitives/README.md).

[stub]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyStub/main.swift
[live]: https://github.com/odybrowser/ody/blob/main/ui/Sources/OdyLive/main.swift
[ui]: https://github.com/odybrowser/ody/blob/main/ui/Package.swift
[odk]: https://github.com/odybrowser/ody/blob/main/odk/Package.swift
[build]: https://github.com/odybrowser/ody/blob/main/CONTRIBUTING.md#build-and-run
[app-engine]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/macOS/AppEngine.swift
[live-engine]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKLive/ChromiumBrowserApplication.swift
[stub-engine]: https://github.com/odybrowser/ody/blob/main/odk/Sources/ODKStub/StubBrowserApplication.swift
[main]: https://github.com/odybrowser/ody/blob/main/core/app/engine.mm
[delegate]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/macOS/ApplicationDelegate.swift
[launch]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Application/macOS/ApplicationLaunch.swift
[store]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Storage/macOS/BrowserStorage+Launch.swift
[creation]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Spaces/SpaceCreation.swift
[style]: https://github.com/odybrowser/ody/blob/main/ui/Sources/Ody/Features/Themes/SpaceStyleEditor.swift
