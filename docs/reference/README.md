# ODK reference

Start with the object that owns the operation. A window can show pages from
several profiles. Changing a search engine affects a profile, opening its
extension popup affects one window, and reloading affects one page.

Looking for a declaration? [Filter all protocol members](members/README.mdx)
by name or type. The index comes from the Swift sources at build time.

## From launch to a page

1. [BrowserApplication](browser/README.md#browserapplication) runs the engine
   and selects a context by profile ID and browsing mode.
2. [BrowserContext](browser/README.md#browsercontext) provides the profile’s
   services and creates pages in a named window.
3. [Browser](browser/README.md#browser) connects that window to the context.
   Its [events](browser/README.md#browserevent) also deliver pages the engine
   opens or restores itself.
4. [Page](page/README.md) exposes the native view, navigation history,
   decisions and events. The same page can [move between windows](page/README.md#pagemovetowindow).

All ten protocols are isolated to the main actor. The examples assume the
caller is already on that actor.

## Find a service

| Task | Start here |
| --- | --- |
| Get suggestions as the user types | [Autocomplete](services/README.md#autocomplete) |
| Change the default search engine or download directory | [BrowserContextPreferences](services/README.md#browsercontextpreferences) |
| Track a transfer or remove it from history | [Downloads](services/README.md#downloads) |
| Manage installed extensions | [Extensions](services/README.md#extensions) |
| Control playback or request picture-in-picture | [MediaSession](services/README.md#mediasession) |
| Inspect an element or open the console | [PageDevTools](services/README.md#pagedevtools) |

See [ODK architecture](../architecture/odk/README.mdx) for how the adapters
connect to the app, or [follow one page through two windows](../learn/page-ownership/README.mdx).
