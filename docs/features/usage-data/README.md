# Usage data

Ody can send its developers a small set of counts: that a copy was installed
or updated, the days it was used, roughly how many Spaces it has and which
features were used that day. This page says exactly what is sent, what is
never sent, how to turn it off and what is still undecided.

**Status.** The code is in the app and does nothing until a release is
built with an endpoint. No release has been built that way, the receiving
service is not deployed and nothing on this page describes data that has
been collected. The [rollout](#rollout) section lists what has to happen
first.

This is Ody's own design. Arc's telemetry was not studied for it and
nothing here follows Arc.

## The setting

Settings ▸ General ▸ Usage Data has one control, **Share usage data**, with
two values.

- **Minimal** sends the events below. It is the default in a release built
  with an endpoint, for a new install and for an update from an earlier
  version alike. No window asks first, and Ody does not look at where you
  are.
- **Off** sends nothing. Choosing it deletes the installation ID, the
  counters and every event that was waiting to be sent, and cancels a
  request that is on its way. Ody does not send a message saying that you
  turned it off.

Off is kept across updates. Choosing Minimal again makes a new random ID, so
the events before and after cannot be joined through the app.

Ody also sends nothing while the environment variable `DO_NOT_TRACK` is
`1`. It deletes the ID and the waiting events for that run and leaves the
stored choice alone. An app opened from the Dock or Finder rarely has that
variable, so the setting is the dependable way.

A build with no endpoint shows the control dimmed at Off with "This build
of Ody sends no usage data." Development builds, the stub app and ad-hoc
packages are such builds.

## What is sent

One request carries up to 20 events.

```json
{
  "schema": 1,
  "installation": "8c1f0c3e-6c0b-4f0e-9b61-2f6f4f6f0a11",
  "events": [
    {
      "id": "5b0e7a0a-93c1-4f55-8f5c-0f3b1d0f6a52",
      "name": "browser.active",
      "day": "2026-12-30",
      "app_version": "1.0.2",
      "app_build": "1234",
      "properties": { "spaces": "3-5" }
    }
  ]
}
```

| Field | What it is |
| --- | --- |
| `installation` | A random UUID made on this Mac for one data directory. It is not derived from the Mac, an account or a profile. |
| `id` | A random UUID for the event. A retry sends the same one, so it is counted once. |
| `day` | The UTC date. No time of day is sent. |
| `app_version`, `app_build` | The version and build number of Ody that recorded the event. |

| Event | Properties | When |
| --- | --- | --- |
| `installation.enrolled` | `kind`: `new`, `existing` or `unknown`. `previous_build` when it is known | Once, when a copy first runs with Minimal |
| `browser.updated` | `previous_build` | At launch, when the build number is higher than at the last launch |
| `browser.active` | `spaces`: `1`, `2`, `3-5` or `6+` | The first [activity](#what-counts-as-activity) of a UTC day |
| `space.created` | `source`: `editor`, `moved_items` or `folder` | You create a Space |
| `space.multiple_used` | None | Once in a week that starts on Monday UTC, at the first activity in a second Space |
| `feature.used` | `feature`, one of the twelve [below](#features) | The first use of a feature on a UTC day |

Nothing else is sent. The receiving service refuses a request that has any
other field, event, property or value.

### Never sent

Ody does not read these for usage data and does not send them: addresses,
domains and page titles, search text and anything typed, page content,
keystrokes, pointer positions, the names or identifiers of windows,
profiles, tabs, Spaces and folders, an account, the Mac's name, model,
serial number or operating system version, your language and your time
zone.

To tell a second Space from the first, Ody keeps the first Space's
identifier of the week in `Analytics/state.json` on your Mac. It is deleted
at the second Space, at the next Monday and when you choose Off, and it is
never sent.

Incognito windows, Little Ody windows and standalone windows are left out
before anything is recorded. Nothing done in them is counted and nothing
done in them starts a request.

### What counts as activity

Activity is counted only in a regular window that has the keyboard while
Ody is the active app, and only for these.

- A tab you select: a click on its row or Favorite tile, a tab command or
  its shortcut, or a tab picked in the Command Bar.
- A navigation you start: an address or search committed in the Command
  Bar, Back, Forward or Reload.
- A click or another activation inside the page you are looking at. This
  comes from the engine, so the stub app never reports it.

Opening Ody, restored windows and tabs, an update check, a tab that loads
in the background, a window that only comes forward and a switch to another
Space are not activity.

### Features

`feature.used` is recorded once per feature and UTC day, and sent only when
that day also has activity. A feature used on a day with no activity is
dropped.

| `feature` | What counts |
| --- | --- |
| `peek` | A Peek opens |
| `split_view` | Tabs join into a Split View, from a command, a menu, a drag, the Command Bar or an ⌥-click |
| `spaces` | You switch to another Space with the dock, a shortcut or the menu, or carry a tab to another Space's edge |
| `profiles` | You create a profile |
| `favorites` | You open a Favorite, drop a tab on Favorites or use Add to or Remove from Favorites |
| `pinned_tabs` | You open a pinned tab, drop a tab in the pinned section or use Pin or Unpin |
| `folders` | You create a folder, open or close one, or drop a tab into one |
| `command_bar` | You pick a result or run a command in the Command Bar |
| `little_ody` | New Little Ody Window or a page's Open Link in Little Ody, from a regular window |
| `import` | An import from another browser finishes writing |
| `ad_blocker` | You change an ad blocker switch or list in Settings, or the site's own switch |
| `memory_saver` | You change the Memory Saver switch or its list of sites, or the site's own switch |

Three of these measure less than their name suggests.

- **Ad blocker and Memory Saver** work without being touched. The event
  says you used their controls. It does not say whether they are on.
- **Profiles** counts creating one. Browsing in two profiles sends nothing
  that tells them apart.
- **Little Ody** opened by the global shortcut or by a link from another
  app is not counted.

## Privacy

Read this before deciding. It describes the design, not a promise about a
running service.

- **Pseudonymous, not anonymous.** Every event from one copy of Ody carries
  the same random ID, so a copy's events can be put together. The ID is not
  your name or your Mac's, but usage data with a stable ID is not
  anonymous.
- **Who processes it.** The request goes to `metrics.odybrowser.com`, a
  [Cloudflare Worker](https://github.com/odybrowser/ody/tree/main/metrics)
  run by Ody's developers. Cloudflare handles the connection and sees your
  IP address, as any server does. The Worker checks the request, replaces
  the installation ID with a keyed hash and sends the events to
  [PostHog](https://posthog.com), which stores them. It does not pass on
  your IP address, your headers or the installation ID itself.
- **Nothing from before.** Ody starts counting at the first launch of a
  release with an endpoint. It does not read history, old files or earlier
  sessions to fill in the past.
- **Turning it off.** Settings ▸ General ▸ Share usage data ▸ Off. It
  takes effect at once.
- **What was already sent.** Off does not delete it. It stays in PostHog
  under the hashed ID. Because Off deletes the ID from your Mac, Ody can no
  longer say which stored events were yours. To have them deleted, copy
  `installation` from `Analytics/state.json` in Ody's data directory before
  choosing Off and send it to the developers with the request. How long
  such a request takes and how long events are kept anyway are among the
  open points below.

### Not settled yet

These depend on accounts and settings that do not exist yet. Each has to be
decided and checked before a release sends anything, and this page updated
with the answer.

- PostHog's region, the plan's event retention and who can open the
  project.
- That the project discards client IP data, has GeoIP enrichment off and
  creates no person profiles. The Worker asks for the last two on every
  event. The project setting is the backstop.
- What Cloudflare keeps about requests to the Worker. The Worker's own
  logging is off in its configuration. Cloudflare's network and security
  logs for the zone are a separate setting.
- A contact address and a response time for deletion requests.
- Whether the law of any place Ody is offered needs consent before
  Minimal, a different default or more notice. No such review has been
  done, and this page claims no compliance.

## Rollout

1. Deploy and check the Worker with the
   [operator checklist](https://github.com/odybrowser/ody/blob/main/metrics/README.md#operator-checklist).
2. Settle every point under [Not settled yet](#not-settled-yet) and edit
   this page.
3. Say it in the release notes of the first release that sends data, and
   on the website.
4. Build that release with the endpoint:

   ```sh
   ODY_ANALYTICS_ENDPOINT=https://metrics.odybrowser.com/v1/events scripts/release.sh 1.1.0
   ```

   `scripts/package.sh --developer-id` writes it to `OdyAnalyticsEndpoint`
   in the app's `Info.plist` and logs which of the two it built. Without
   the variable the release sends nothing, as every release so far.

To stop collecting, publish a release built without the variable. Removing
the Worker stops delivery at once: each copy keeps at most 100 events for
at most seven days, retries a few times a day and then drops them.

## How it works

| Part | File | Does |
| --- | --- | --- |
| Events and their values | `Analytics/AnalyticsFact.swift` | The closed list of events, features and buckets |
| Rules | `Analytics/AnalyticsState.swift` | Once a day, once a week, the queue, its limits and the retry delay |
| Enrollment | `Analytics/AppRelease.swift` | `new`, `existing` or `unknown` from what the launch knows |
| Files | `Analytics/AnalyticsFiles.swift` | `Analytics/control.json` and `Analytics/state.json` in the data directory |
| Client | `Analytics/AnalyticsClient.swift` | One per app, on the main actor. Records, saves, sends |
| Endpoint and transport | `Analytics/macOS/AnalyticsClient+Live.swift` | Reads `Info.plist`, sends with a session that keeps no cookies or cache |
| Window gate | `Windows/macOS/WindowUsage.swift` | Regular, key and active, checked before the client is called |
| Command tables | `Commands/WindowCommand+Usage.swift`, `Sidebar/SidebarCommand+Usage.swift` | Which commands and drops count as what |
| Setting | `Settings/macOS/AnalyticsPreferences.swift` | The control and its text |
| Worker | `metrics/src/` | Validation, limits, the keyed hash and the request to PostHog |

The portable files build as `OdyAnalytics`, which depends on nothing.
`ApplicationScope` owns the one client, and every window and profile
reports to it.

**Enrollment.** `BrowserStorage.open` reports whether the launch wrote a
first data directory (`fresh`), read an existing one, or migrated the
earlier `sidebar.json` (`migrated`). `SoftwareUpdate.buildBeforeLaunch`
holds `lastLaunchedBundleVersion` as it was before this launch overwrote
it. The update banner reads the same value, so its behavior is unchanged.

| Data directory | Earlier build | `kind` |
| --- | --- | --- |
| Fresh | None recorded | `new` |
| Fresh | Any | `unknown` |
| Existing | Lower than this build | `existing`, with `previous_build` |
| Existing | None, the same or higher | `unknown` |
| Migrated | Lower than this build | `existing`, with `previous_build` |
| Migrated | None, the same or higher | `existing` |

Choosing Minimal after Off and a state file that cannot be read both
enroll as `unknown`.

**Sending.** An event is saved to `state.json` when it is recorded. A
request goes out 30 seconds later with up to 20 events. Accepted events
leave the queue. A request the Worker refuses as malformed is dropped,
since sending it again cannot succeed. A failed or throttled request waits
one minute, then two, doubling to six hours at most, and the wait survives
a restart. The queue holds 100 events and drops the oldest, and an event
older than seven days is dropped unsent. A day counts at most 20 created
Spaces.

**Failing closed.** A `control.json` that cannot be read, or that holds a
value or version this build does not know, means Off and is rewritten as
Off. The app accepts an `https` endpoint only when its bundle identifier is
`org.odybrowser.Ody`, so a renamed or re-signed copy of a release sends
nothing. An `http` endpoint is accepted only for `127.0.0.1` and
`localhost`, which is how a test copy reaches a local Worker.

## Decisions

All of these are Ody's own.

- **The choice lives in the data directory**, beside the ID it governs, and
  not in preferences. A second data directory is a second installation with
  its own choice.
- **`app_build` is sent** beside `app_version`, so `previous_build` has
  something to be compared with.
- **A Space switch is feature use, not activity.** `feature.used` with
  `spaces` therefore waits for the day to become active, as every feature
  does.
- **A feature does not make a day active.** Only the three kinds of
  activity do, so `browser.active` means the same thing whichever features
  exist.
- **`DO_NOT_TRACK` clears for the run and stores nothing.** Removing the
  variable enrolls again as `unknown` with a new ID.
- **The Worker turns a day into noon UTC** on that day, so a retry of an
  event has the same time and PostHog can merge the two.
- **No kill switch from the server.** The app reads nothing from the
  Worker but a status code.

## What is not measured

- Uninstalls, and a copy that is never opened again.
- A copy offline for more than seven days loses the events of the days it
  could not send.
- A reset or re-enabled copy counts as a new installation. Two data
  directories count as two. A copied data directory counts as one.
- How many copies have chosen Off. Nothing is sent for them, by design.
- Keyboard-only use of a page with no tab selection or navigation that day.
  The engine's signal follows a click, a paste or a page's activation.
- A debugging client is not told apart from a person. One attached to Ody
  with a remote debugging port grants pages activation, and the engine
  reports that as it reports a click. It counts under the same rule: only
  in a regular window that has the keyboard while Ody is the active app.

## Verification

Checked with synthetic data against a local Worker and a local stand-in for
PostHog. No request left the Mac, and nothing here ran on Cloudflare or
PostHog.

- **Worker**, in `wrangler dev`: a valid batch is accepted and 19 kinds of
  malformed request are refused, with 405, 404 and 415 for the wrong
  method, path and content type. The request it sends carries the token,
  the keyed hash and the events, and no IP address, cookie, client header
  or installation ID. Both rate limits answer 429. A failing, throttling or
  partly storing upstream gives 503, and a retry is identical in `uuid`,
  `event`, `distinct_id` and `timestamp`.
- **Rules**, with the portable files and the real transport under a fake
  clock: the enrollment table, once a day, once a week, features held until
  activity, the day and week change, queue limits, an update, a restart
  with the same event IDs, Off with events waiting and with a request in
  flight, a new ID after Off, unreadable files, `DO_NOT_TRACK` and the
  endpoint rule.
- **Stub app**, a renamed copy on scratch data: a build with no endpoint
  writes no `Analytics` folder and sends nothing. With an endpoint, a fresh
  directory enrolls as `new`, an existing one with an earlier build as
  `existing` with `previous_build`, and an existing one without as
  `unknown`. A higher build sends `browser.updated` once, with the same
  event ID across three launches until it is delivered. A stored Off with
  an event waiting deletes it and sends nothing, as does `DO_NOT_TRACK=1`.
  An unreadable control file and one from a newer version become Off. A
  restored window that has the keyboard counts no activity. The app's
  request has `User-Agent: Ody`, `Accept-Language: en` and no cookie.
- **Live engine**, a renamed copy around an existing engine build, pages
  driven through the Chrome DevTools MCP: launch with a restored tab counts
  nothing. Page activation in the regular window that has the keyboard
  records `browser.active` once, keeps the Space's identifier on the Mac
  and reaches the stand-in through the Worker with only the bucket. The
  same signals count nothing while the copy is in the background, while a
  first-run dialog has the keyboard, and for a click inside a Little Ody
  window. A link from another app that opens a Little Ody window counts
  nothing.

Not run in the app, because they need the native interface and only page
automation was allowed: the Settings control and its switches, every menu,
shortcut and sidebar trigger, Space creation and the second Space, Peek,
Split View, the Command Bar, import, the Little Ody command, an Incognito
window and a second regular window. Their code was read and builds. Their
rules ran in the harness above.
