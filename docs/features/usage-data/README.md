# Usage data

**Ody 1.2.0 and earlier send no usage data.** The
[metrics Worker](https://github.com/odybrowser/metrics) is live and has
been checked with synthetic reports. Deploying the Worker cannot turn on
reporting in an installed copy of Ody. That requires an
[update built with the endpoint](#rollout).

We use reports to estimate how many installations stay active, which
features people use and how quickly updates reach them. One person can
have several installations.

When reporting is enabled, Ody sends installation and update events,
the days Ody was active, a rough count of Spaces and which features were
used. This page explains what counts as activity and how to turn reporting
off.

## The setting

Settings ▸ General ▸ Usage Data has one control, **Share usage data**, with
two values.

- **Minimal** sends the events below. It is the default in a release built
  with an endpoint, for a new install and for an update from an earlier
  version alike. No window asks first, and Ody does not look at where you
  are. The first report can leave your Mac before you open Settings.
- **Off** sends nothing. Choosing it deletes the installation ID, the
  counters and every event that was waiting to be sent, and cancels a
  request that is on its way. Ody does not send a message saying that you
  turned it off. A report already in transit may still arrive.

**Want earlier reports deleted?** [Copy your installation ID](#request-deletion)
before choosing Off or starting Ody with `DO_NOT_TRACK=1`.

Off is kept across updates. Choosing Minimal again makes a new random ID, so
the events before and after cannot be joined through the app.

Off stops Ody measuring and sending the moment you choose it, whether or
not it can be written to disk. If Ody cannot save a choice, the control
says so in red and offers **Try Again**.
[When a choice cannot be saved](#when-a-choice-cannot-be-saved) says what
that means after a restart.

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
Ody is the active app. A command has to start in such a window and end in
one. Only these count.

- A tab that comes into view because you selected it: a click on its row
  or Favorite tile, a tab command or its shortcut, the tab switcher, or a
  tab, address or search opened in front from the Command Bar. It is
  counted after the selection, for the Space that is then shown, so a tab
  picked in another Space counts for that Space. Selecting the tab already
  shown, and a command that changes nothing, are not counted.
- A navigation you start in the tab you are looking at: an address or
  search committed in the Command Bar, Back, Forward or Reload.
- A click or another activation inside a page you can see: the shown tab, a
  pane of the shown Split View or the Peek in front. This comes from the
  engine, so the stub app never reports it.

Opening Ody, restored windows and tabs, an update check, a tab opened or
loaded in the background, a page you cannot see, a window that only comes
forward and a switch to another Space are not activity.

### Features

`feature.used` is recorded once per feature and UTC day, and sent only when
that day also has activity. A feature used on a day with no activity is
dropped.

| `feature` | What counts |
| --- | --- |
| `peek` | A Peek opens |
| `split_view` | Tabs join into a Split View, from a command, a menu, a drag, the Command Bar or an ⌥-click |
| `spaces` | A switch with the dock, a shortcut or the menu shows another Space, or you carry a tab to another Space's edge |
| `profiles` | You create a profile |
| `favorites` | A selection that counts as activity lands on a Favorite, or you drop a tab on Favorites or use Add to or Remove from Favorites |
| `pinned_tabs` | A selection that counts as activity lands on a pinned tab, or you drop a tab in the pinned section or use Pin or Unpin |
| `folders` | You create a folder, open or close one, or drop a tab into one |
| `command_bar` | You pick a result or run a command in the Command Bar, whatever it then does |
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

- **Installation ID.** When reporting starts, Ody creates a random ID.
  Reports with the same ID can be linked, so the data is pseudonymous.
- **Cloudflare.** Reports go to `metrics.odybrowser.com`.
  Cloudflare sees the IP address for the connection. Ody's
  [Worker](https://github.com/odybrowser/metrics) uses that address for
  rate limiting and replaces the installation ID with a keyed hash.
  The Worker omits the original ID, the client's IP address and the
  client's request headers from the request it sends to PostHog.
  Worker logging and Logpush are disabled in the Worker configuration.
  Cloudflare's [Security Analytics](https://developers.cloudflare.com/waf/analytics/security-analytics/)
  can show IP addresses in sampled requests and up to 31 days of history
  on the Free plan. This window does not cover every Cloudflare log.
- **[PostHog](https://posthog.com).** The project is hosted in the US. At the December 2026
  setup check, only the organization's owner had access. The free plan
  defaults to 12 months of event retention. [Cleanup](https://posthog.com/docs/privacy/data-storage)
  runs separately, so removal can take longer. The project discards IP
  addresses and has location enrichment and automatic capture disabled.
  The Worker asks PostHog to skip person profiles for each event.
- **Upgrades.** On first enrollment, Ody can report the previous build
  number to distinguish an upgrade from a new installation. It never
  reconstructs past activity from browsing history or earlier sessions.
- **Turning it off.** Settings ▸ General ▸ Share usage data ▸ Off. It
  takes effect at once.

### Request deletion

Off stops new reports. It does not erase reports already received. To ask
us to delete those, save your installation ID **before** choosing Off.

1. In Finder, press **Shift–Command–G** and enter
   `~/Library/Application Support/Ody/Analytics/`. If Ody still uses
   `Oa` or you chose a custom data directory, open its `Analytics`
   folder instead.
2. Open `state.json` in a text editor and copy only the value of
   `installation`. Keep it private. The file can also contain a local
   Space identifier and queued events. Never send the file or post the
   ID in a GitHub issue.
3. Choose Off to stop further reports. Email the saved ID to
   [privacy@odybrowser.com](mailto:privacy@odybrowser.com) and ask us to
   delete the reports for that installation. **We will respond within
   30 days.** Deletion can take longer.

We use the ID to reproduce the hash and find the matching reports in
PostHog. We cannot find them by email address. Each data directory has
its own ID. If you turned reporting off and back on, the new ID cannot
locate reports under the previous one.

### Not settled yet

Before enabling reporting, Ody's developers still need to:

- Verify account and zone logging, including Logpush, Log Explorer and
  retention settings. The December 2026 check could read the Worker
  configuration but had no permission to read those separate controls.
- Verify deletion by hashed installation ID for events without a person
  profile. Confirm removal with synthetic data before relying on it.
- Review where prior consent or additional notice is required. Minimal
  starts automatically for new installations and upgrades. If the default
  or notice must change, make that change before enabling reporting.

## Rollout

1. Recheck the live Worker and PostHog settings using the
   [operator checklist](https://github.com/odybrowser/metrics#operator-checklist).
2. Settle every point under [Not settled yet](#not-settled-yet) and edit
   this page.
3. Verify that the [website disclosure](https://odybrowser.com/privacy/)
   is live. Put the default, the Off setting and the deletion instructions
   in the release notes for the first version that enables reporting.
4. Set `version` to the approved release number and build with the endpoint:

   ```sh
   ODY_ANALYTICS_ENDPOINT=https://metrics.odybrowser.com/v1/events scripts/release.sh "$version"
   ```

   `scripts/package.sh --developer-id` writes it to `OdyAnalyticsEndpoint`
   in the app's `Info.plist` and logs which of the two it built. Without
   the variable the release sends no usage data.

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
| Endpoint and transport | `Analytics/macOS/AnalyticsClient+Live.swift` | Reads `Info.plist`, sends with a session that keeps no cookies or cache and follows no redirect |
| Window gate | `Windows/macOS/WindowUsage.swift` | Regular, key and active, checked before a command runs and before the client is called. Runs the command, then credits what it changed |
| Command tables | `Commands/WindowCommand+Usage.swift`, `Sidebar/SidebarCommand+Usage.swift` | Which commands and drops count as what, as a `UsageTrigger` |
| Visible pages | `Windows/macOS/PageEvents.swift` | Passes a page's activation on only from a shown pane or the Peek in front |
| Setting | `Settings/macOS/AnalyticsPreferences.swift` | The control, its text and a failed save |
| Worker | [odybrowser/metrics](https://github.com/odybrowser/metrics/tree/main/src) | Validation, limits, the keyed hash and the request to PostHog |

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

**Crediting.** `WindowUsage.performing` takes a command's `UsageTrigger`
and the command. It notes the shown tab and Space, runs the command and
compares. `shows` counts activity only when another tab is now shown,
`switchesSpace` counts `spaces` only when another Space is, and `navigates`
and `uses` count as they are. Window commands, sidebar commands, the tab
switcher, the Spaces dock and a Command Bar action that opens in front all
go through it, so each is credited to where it ended and a command that
did nothing is credited nowhere.

**Sending.** An event is written to `state.json` first and kept only when
that write succeeded. A request goes out 30 seconds later with up to 20
events. Accepted events leave the queue. A request the Worker refuses as
malformed is dropped, since sending it again cannot succeed. A failed or
throttled request, a redirect and a 5xx wait one minute, then two, doubling
to six hours at most, and the wait survives a restart. The queue holds 100
events and drops the oldest, and an event older than seven days is dropped
unsent. A day counts at most 20 created Spaces.

**Failing closed.** A `control.json` that cannot be read, or that holds a
value or version this build does not know, means Off and is rewritten as
Off.

### The endpoint

The app sends to the address in `OdyAnalyticsEndpoint` of its `Info.plist`
and nowhere else. It accepts that value in two forms only.

| Bundle identifier | Accepted value |
| --- | --- |
| `org.odybrowser.Ody` | Exactly `https://metrics.odybrowser.com/v1/events`. Another host, path, query, port or scheme, a local address included, means no endpoint |
| Any other | `http` to `127.0.0.1` or `localhost`, which is how a test copy reaches a local Worker. The first-party address is refused |

The session follows no redirect. A redirect from the Worker's address is
treated as a failed request, and the events wait for the next try.

`scripts/package.sh` writes the key only in a `--developer-id` build and
refuses any value but the first-party address.

These are checks on text in the bundle and not a security boundary. The
app does not verify its own signature or who built it.

- A development build, the stub app and an ad-hoc package send nothing
  because nothing wrote the key. An ad-hoc package has the release bundle
  identifier, so the identifier alone does not keep it quiet.
- Someone who edits a copy's `Info.plist` can make that copy send its own
  usage data to the first-party address, or to a port on the same Mac
  after changing the identifier. The edit cannot name another server.
- Someone who changes the app's code can make it do anything. Nothing here
  addresses that.

### When a choice cannot be saved

The choice and the ID live in files, and a file can fail to be written: a
full disk, a read-only volume, changed permissions.

- **Nothing is sent that is not on disk.** State is written first and kept
  in memory only when the write succeeded. An event that could not be
  saved is not recorded, and no request carries an event ID or an
  installation ID that the file does not hold. A launch whose first write
  fails sends nothing in that run, the stored queue included.
- **Off stops the running app first.** Measuring stops and the request and
  its timer are cancelled before any file is touched. Ody then writes Off
  and deletes `state.json`. If the file cannot be deleted, Ody empties it
  in place. If either step fails, usage data stays off until Ody quits,
  and the control shows "Ody could not save Off or delete its usage data
  file" with Try Again.
- **Minimal that cannot be saved stays Off**, with its own message and Try
  Again.
- **Try Again** repeats the choice. Once the disk can be written it stores
  the choice and, for Off, removes the file.

What Ody cannot do: when nothing in the data directory could be written
and Ody quits before a Try Again succeeds, the stored choice is still
Minimal. The next launch reads it. While the directory still cannot be
written that launch sends nothing, as above. If the directory can be
written again by then, usage data resumes with the ID it had. If only
`state.json` could be emptied, the next launch enrolls again as `unknown`
with a new ID. Ody keeps the choice nowhere else, so it has no second place
to remember an Off that the disk refused. The message in Settings says
that usage data may resume after Ody quits.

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
- **A selection is credited after it happened**, to the Space then shown,
  and not when the command was given. A command that showed nothing new
  counts nothing.
- **Selecting the tab already shown is not activity.** Nothing came into
  view.
- **A failed save is shown and not hidden.** Off still stops the running
  app. Ody does not pretend the choice will survive a restart when it
  could not write it.
- **The control ends at the row's right edge at its own width**, in line
  with the switches and buttons above it. The column other Settings popups
  share centres a popup in 180 points, which left these two short titles
  about 43 points short of that edge.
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
- A command that finds nothing to do is not always told apart from one
  that worked. Back, Forward and Reload count when they are run, and
  `command_bar` counts when a result is picked, whether or not a page then
  moves.
- A debugging client is not told apart from a person. One attached to Ody
  with a remote debugging port grants pages activation, and the engine
  reports that as it reports a click. It counts under the same rule: only
  in a regular window that has the keyboard while Ody is the active app.

## Verification

### Deployed Worker

On 2026-12-31 UTC, the [production check](https://github.com/odybrowser/metrics#verification)
sent synthetic reports for two days from one simulated installation.
PostHog showed two events after one was sent twice. Both carried the
expected hash and no client IP or location fields. No matching person
profile was created. The Worker rejected a request with an extra field.

The December 2026 settings check confirmed the custom domain, all three
secret names and separate rate limit namespaces for this Worker. PostHog
uses UTC, discards IP addresses and has GeoIP, autocapture, session replay,
heatmaps, surveys and automatic exception capture disabled. The usage
dashboard excludes the synthetic version and build.

The production GET response and rate-limit enforcement remain unverified.
The [rollout](#rollout) is still pending.

### Local checks

The following checks used synthetic data, a local Worker and a stand-in
for PostHog. These requests stayed on the Mac.

- **Worker**, in `wrangler dev`: a valid batch is accepted and 19 kinds of
  malformed request are refused, with 405, 404 and 415 for the wrong
  method, path and content type. A second run sent 19 more: event names
  that are arrays, numbers, objects, `null` or inherited names such as
  `constructor` and `__proto__`, and properties with the same. All were
  refused with 400 and none reached the stand-in. The request the Worker
  sends carries the token, the keyed hash and the events, and no IP
  address, cookie, client header or installation ID. Both rate limits
  answer 429. Thirty-two kinds of upstream answer, four redirects among them, gave what the
  [Worker's page](https://github.com/odybrowser/metrics#posthogs-retry-and-duplicate-rules)
  says: 202 only when every `uuid` sent came back `ok`, `warning` or
  `drop`. A retry is identical in `uuid`, `event`, `distinct_id` and
  `timestamp`.
- **Rules**, with the portable files and the real transport under a fake
  clock: the enrollment table, once a day, once a week, features held until
  activity, the day and week change, queue limits, an update, a restart
  with the same event IDs, Off with events waiting and with a request in
  flight, a new ID after Off, unreadable files, `DO_NOT_TRACK` and the
  endpoint table. With the data directory made read-only: Off stops at
  once and reports the failed save, a relaunch sends nothing, a failed
  write records nothing, only saved IDs were sent, Try Again works once
  the directory is writable, and the case Ody cannot handle behaves as
  [described](#when-a-choice-cannot-be-saved). A 302 and a 307 from the
  local Worker's address to a second local listener were not followed, and
  the events stayed queued.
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
- **Stub app, crediting**, with a temporary script inside the app that
  called the same entry points the interface calls, two Spaces and
  synthetic tabs. It was removed after the run and is not in the source.
  Restored in one Space, a Command Bar pick of a tab in the other counted
  for the other, and a page signal there added no second Space. Activity in
  the first Space and then a pick, a sidebar reveal, a routed open or a
  tab command in the other recorded `space.multiple_used`. Nothing counted
  for a tab that does not exist, the tab already shown, a background open,
  a missing Space, a page signal from a hidden tab or from another Space,
  an Incognito window, a regular window without the keyboard, including a
  command that brought it forward, and Ody in the background. A page signal
  from the second pane of the shown Split View counted. A Favorite and a
  pinned tab reached from the Command Bar, by Next Tab or from the tab
  switcher counted `favorites` and `pinned_tabs`, and a Favorite shown
  without a command counted nothing. Opening the tab switcher and
  cancelling it counted nothing, and accepting a tab counted.
- **Live engine**, a renamed copy around an existing engine build, pages
  driven through the Chrome DevTools MCP: launch with a restored tab counts
  nothing. Page activation in the regular window that has the keyboard
  records `browser.active` once, keeps the Space's identifier on the Mac
  and reaches the stand-in through the Worker with only the bucket. The
  same signals count nothing while the copy is in the background, while a
  first-run dialog has the keyboard, and for a click inside a Little Ody
  window. A link from another app that opens a Little Ody window counts
  nothing.

Not run through the interface, because that needs clicks and keys in the
native window and only page automation was allowed: the Settings control,
its failure message and Try Again, every menu, shortcut and sidebar
trigger, Space creation, Peek and a page signal from one, a Command Bar
link that opens in Little Ody, import and the Little Ody command. Their
code was read and builds, and their rules ran in the harness and the
script above. The script calls the entry points directly, so it does not
show that a click or a key reaches them. For the same reason the control's
place at the row's right edge was built and never looked at in a run.
