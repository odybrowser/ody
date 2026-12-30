# Engine parity and hardening

**Design decision · Phase 15.** A static comparison of Ody's patch series
with ArcCore and Dia's engine left a list of leads. Phase 15 checked each one
against Ody's own checkout on Chromium 159.0.8154.113, changed what the check
justified and recorded the rest.

Three things changed:

- Core turns off Blink's `InstallElement` and `WebAppInstallation` at
  startup, as ArcCore does.
- [Patch 0059](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md) backports upstream's fix
  for a browser crash when text is inserted with nothing marked.
- The [patch list](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md) has a row for every
  patch again.

Phase 15 changed nothing else and left Certificate Transparency, blocked
pop-ups and infobars to the author. The engine completeness phase that
followed built the last two and looked further into the first. Their
sections say what was built, and [Open decisions](#open-decisions) has what
still waits.

A later trial moved four of Chrome's UI factories into Core.
[Factories defined in Core](#factories-defined-in-core) has what moved, what
it saved and how it was checked.

Patch 0062 ends the wait a debugger left on an opener whose pop-up the app
turned away. [The wait under a debugger](#the-wait-under-a-debugger) has the
cause and how it was checked.

## Every item

Each item ends in one of four states. A **match** already behaves as
intended. A **gap** is confirmed and either fixed here or deferred with a
reason. A **hypothesis** could not be confirmed and drives no change. A
**difference** is deliberate and stays.

| Item | State | What happened |
| --- | --- | --- |
| [Blink install features](#blink-install-features) | Gap, fixed | Off at startup in Core |
| [Text inserted with nothing marked](#text-inserted-with-nothing-marked) | Gap, fixed | Patch 0059, upstream's own fix |
| [Patch list](#patch-list) | Gap, fixed | Rows for 0025–0029, 0031, 0056, 0057 and 0059 |
| [Certificate Transparency](#certificate-transparency) | Gap, the author's decision | Not evaluated today, which is upstream's default for an embedder. Unchanged. [What enforcement needs](#what-enforcement-needs) is recorded |
| [Notifications](#notifications) | Match | Permission, delivery, close, click and private windows work |
| [HTTP authentication, external protocol, unresponsive page](#prompts-chrome-shows) | Match | Chrome's own dialogs show. Unchanged |
| [Blocked pop-ups](#blocked-pop-ups) | Difference, gap fixed | Ody blocks and Arc does not. Ody now says so and offers the pop-up |
| [Infobars](#infobars) | Gap, fixed for confirmations | Three confirmations reach an Ody banner. Notices are still dropped, each listed |
| [Translate](#translate) | Gap, deferred | Needs a Google API key first |
| [Autofill popup while obscured](#autofill-popup-while-obscured) | Hypothesis | Arc's guard is its own code and its trigger is unknown |
| [GPU sandbox rule](#gpu-sandbox-rule) | Difference | Ody keeps upstream's narrower profile |

## Blink install features

`InstallElement` and `WebAppInstallation` are stable on desktop in 159. They
give a page the `<install>` element and `navigator.install()`, which start
Chrome's web app install flow. Ody has no installed web apps, so nothing in
its shell answers that flow. ArcCore and Dia turn both off in the Blink entry
of their compiled startup overrides.

Core now names both in the list of features `RunEngine` turns off. A feature
the user names on the command line still wins, as for the rest of the list.

Before the change a page in a scratch copy saw `navigator.install` and
`HTMLInstallElement` as functions. After it both are undefined and
`<install>` is an unknown element.

### The startup list

The list in `core/app/engine.mm` is ArcCore's set of compiled overrides on
159. The comment that said so moved here with this change:

- The omnibox override is set on its own, after the list.
- Arc adds the occluded-window automatic picture-in-picture override unless
  its remote configuration names the feature. Ody always adds it.
- `KeychainKeyProviderUserDataDirProtection` is off because Ody's user data
  directory is not Chrome's default. With the feature on, such a directory
  loses the key its cookies and passwords were stored with.

## Text inserted with nothing marked

`-[RenderWidgetHostViewCocoa insertText:replacementRange:]` updates its copy
of the selection before the renderer answers. In 159 it adds the text's
length to the start of the marked range. With nothing marked that start is
`NSNotFound`. For an empty string the sum is −1 after truncation, and
`gfx::Range` fails its checked cast, which ends the browser process.

The baseline engine reproduced it. In a scratch copy, marking an empty string
and then inserting an empty string into a focused text field killed the
browser with a trap in that method.

Upstream fixed it on 2026-11-12 in
[b151c4051d2a](https://github.com/chromium/chromium/commit/b151c4051d2a)
(crbug.com/579581959): with nothing marked, the text starts at the selection.
Patch 0059 is that change without its unit test. ArcCore guards the same
lines its own way, by skipping the selection update. Ody takes upstream's
lines so the patch drops out at the Chromium update that has them.

With the patch the same sequence leaves the browser running, and the
selection moves as upstream's test expects: an empty insert leaves it in
place, and text inserted after a cancelled composition lands at the
selection.

## Patch list

`chromium/patches/README.md` had no row for 0025–0029, 0031, 0056 and 0057.
Each row was written from its patch. The list now has one row for each of
the 59 Chromium patches, one for the DevTools frontend patch and one for the
FFmpeg patch.

## Certificate Transparency

Ody validates certificates with Chrome's verifier and the Chrome Root Store.
It does not evaluate Certificate Transparency. That is upstream's default
for any build without Google Chrome branding:
`CertificateTransparencyAskBeforeEnabling` is off, and both of its readers
follow it. `SystemNetworkContextManager` leaves CT policy enforcement out of
the network service's parameters, and the PKI metadata component skips the
log list.

Upstream's
[guidance for embedders](https://chromium.googlesource.com/chromium/src/+/main/net/docs/certificate-transparency.md#Supporting-Certificate-Transparency-for-Embedders)
says embedders do not have enforcement on by default. It asks them to
contact chrome-certificate-transparency@google.com before enabling it,
because enforcement depends on a log policy and on log-list updates that
keep pace with Chrome. The feature's own definition in
`chrome/browser/browser_features.cc` says the same.

Arc enforces it. By a static read, ArcCore replaces upstream's feature with
a flag of its own that defaults to on, and Arc's app reads a
`certificateTransparencyEnabled` flag that is on.

Two runs of the same engine on 2026-12-27 show the difference. Each loaded a
public site whose certificate chains to a public root.

| Run | CT requirement | CT compliance | SCTs read |
| --- | --- | --- | --- |
| Default | Not required | Details not available | 0 |
| `--enable-features=CertificateTransparencyAskBeforeEnabling` | Requirements met | Complies via SCTs | 4, all verified |

With the feature on, certificates from a locally installed root stayed "not
required", so an HTTPS-inspecting proxy keeps working. The PKI metadata
component was present in the test profile, so Ody already receives Google's
log list. Chrome's enforcer stops enforcing when its log list is more than
70 days old.

Phase 15 leaves the default as it is. Turning enforcement on changes which
sites load and adds a dependency on Google's log-list delivery, and upstream
asks an embedder to make contact first. That is the author's decision.

### What enforcement needs

An investigation on 2026-12-27, by reading only. Nobody was contacted, no
policy changed and enforcement stays off.

**Upstream's guidance.** The
[embedder section](https://chromium.googlesource.com/chromium/src/+/main/net/docs/certificate-transparency.md#Supporting-Certificate-Transparency-for-Embedders)
on Chromium's main branch reads the same as the copy in the pinned checkout:
embedders "do NOT have CT enforcement enabled by default" and are "VERY
STRONGLY encouraged to contact" the Certificate Transparency team before
they enable it. Chrome's
[log list page](https://googlechrome.github.io/CertificateTransparency/log_lists.html)
is stricter about the data itself: "Chrome's CT log lists may not be used to
facilitate CT enforcement in TLS clients other than Chrome without explicit
written permission from Chrome's CT team." The same page says the lists
change daily, carry no service level and announce changes on the ct-policy
list.

**The pinned code.**

| Part | What it does |
| --- | --- |
| `kCertificateTransparencyAskBeforeEnabling` | Off without Google Chrome branding. Its comment repeats the request to ask first, and it is Chrome's kill switch too |
| `SystemNetworkContextManager::IsCertificateTransparencyEnabled` | Reads the feature and sets `enforce_chrome_ct_policy` for the network service, at three call sites |
| `PKIMetadataComponentInstallerService` | Hands the component's CT configuration to the network service only when the feature is on. The component is downloaded either way |
| `ChromeCTPolicyEnforcer::IsLogDataTimely` | Stops enforcing when the log list is more than 70 days old |
| `components/certificate_transparency/data/log_list.json` | The list compiled into this engine: version 97.3, dated 2026-11-16, 11 operators. An Ody that never received the component would enforce from it until late January 2027 and then stop |

So enabling it is one feature name in Core's startup list, and everything
around that line is what has to be decided first.

**Before enforcement.**

1. **Contact and permission.** The author writes to Chrome's CT team, as the
   guidance asks, and gets the written permission the log list page requires
   for using Chrome's lists in another client. Ody has not done either.
2. **A log list Ody may rely on.** Today the list would come from Google's
   component updater, which is the delivery the permission is about. The
   alternatives are a list Ody publishes itself or enforcement only from the
   compiled copy, which lapses 70 days after each engine build.
3. **A release cadence that keeps pace.** With component delivery, a client
   offline for 70 days stops enforcing, which fails open. With a compiled
   list only, every release older than 70 days does.
4. **A switch.** A way to turn enforcement off for every user without a
   release, as Chrome uses the same feature for. Ody has no remote switch
   today.
5. **What the user sees.** A site that fails is an interstitial of Chrome's,
   `ERR_CERTIFICATE_TRANSPARENCY_REQUIRED`. Its wording and whether Ody
   offers a way past it are undecided.
6. **Exemptions.** Certificates from a locally installed root stay exempt, as
   the run above showed. Chrome also exempts hosts by enterprise policy.
   Whether Ody honours those policies was not checked.
7. **A test plan.** Sites that must load, sites that must fail, an expired
   log list, a profile without the component, and a machine behind an
   inspecting proxy.

### Who each step waits on

A second pass on 2026-12-28 sorted that list by who can act. It read the
pinned source again and changed nothing: nobody was contacted, no list of
Chrome's was used to enforce anything and the default is as it was.

| Step | Waits on | State |
| --- | --- | --- |
| 1. Contact and permission | The author, and then Chrome's CT team | Not started. Everything that turns enforcement on for a user waits on it |
| 2. A log list Ody may rely on | The author's choice, after the answer to step 1 | Open. The compiled list and the component are both Chrome's lists, so neither is free of the permission |
| 3. A release cadence | The author | Open. It follows from step 2 |
| 4. A switch | Nobody outside. Ody has no remote configuration, so this is its own piece of work | Not built, and not started here: a switch for a feature that is off is unused code |
| 5. What the user sees | Nobody outside | Read: Chrome's interstitial offers a way past this error. `IsFatalError` in `ssl_error_options_mask.cc` lists `ERR_CERTIFICATE_TRANSPARENCY_REQUIRED` with the errors a user may proceed through. Ody shows Chrome's certificate interstitials already. Not seen for this error, as no site failed in the runs above |
| 6. Exemptions | Nobody outside | Read: `ProfileNetworkContextService` hands `CertificateTransparencyEnforcementDisabledForUrls` and its key-hash companions to the network service from the profile's preferences, with no reference to the feature. A build without Google branding reads managed policy under its own bundle identifier (`ChromeBrowserPolicyConnector`). So a managed Mac could exempt a host in Ody. Not run: it needs a managed preference on the machine |
| 7. A test plan | Nobody outside, for the runs with the feature given on the command line of a scratch copy | Two of its rows are in the table above. The rest were not run here, as they prove nothing until step 1 is answered |

The command-line runs are a developer's own test of the pinned engine and
ship nothing. A default build of Ody enforces nothing and uses no log list
for enforcement, whether or not the component is on disk.

What the author has to do is step 1 and, from its answer, the choices in
steps 2 and 3. What can be done here without the author is a scratch run of
step 7's remaining rows and a managed-preference check of step 6. Neither
was started, so nothing here stands between the author and that first
message.

## Notifications

Chromium posts a page's notification through `NSUserNotificationCenter`
under Ody's bundle. Ody adds no notification code of its own.

| Step | Result in a scratch copy |
| --- | --- |
| Permission | The page's request arrives as an Ody permission request. Allowing it grants the site |
| Delivery | The notification is delivered, and the page gets `show`. Its identifier carries the profile, the private flag and the origin |
| Close by the page | `close()` removes it from the delivered list |
| Dismissal | The page gets `close` |
| Click | The page gets `click`, and its tab comes forward through Core's activation request |
| Private window | The regular profile's grant does not carry over. The request is denied without a prompt and nothing is delivered |

A second regular profile was not exercised. The click and the dismissal were
delivered to Chromium's notification delegate in process, not by a pointer
on a banner. Whether macOS drew a banner was not observed.

## Prompts Chrome shows

HTTP authentication, the external protocol prompt and the unresponsive page
dialog are Chrome's own Views dialogs. Chrome's code raises them, and Ody's
dialog host gives each a place. All three appeared on 159:

| Prompt | Seen |
| --- | --- |
| HTTP authentication | "Sign in", in a regular and in a private window |
| External protocol | "Open System Settings?" for a scheme with a registered app. A scheme with no app does nothing, as in Chrome |
| Unresponsive page | "Page Unresponsive", only while the app window is active, which is Chrome's rule |

The dialogs are windows of their own, centred on the screen, not sheets on
the app window. Arc forwards these three to its app and draws them itself.
What Arc's versions look like is not recorded, so replacing Chrome's dialogs
is left for a slice that starts from that look.

## Blocked pop-ups

Ody keeps Chrome's pop-up blocker. A page that opens a window without a user
gesture gets `null`, in regular and private windows. Until the engine
completeness phase nothing told the user, and the only way to let a site
through was Pop-Ups and Redirects in the site's settings.

Arc does not block these. A live run found a pop-up from a visible tab
opens with no indicator, and Arc's Site Control Center carries the string
"Popup blocking is not supported in Arc." Following Arc here would remove a
protection Ody has, so the blocker stays.

The indicator is Ody's own design, as Arc has none. The
[navigation note](../../features/navigation/README.md#blocked-pop-ups) has
the surface. The contract across the layers:

| Layer | Holds |
| --- | --- |
| Chromium | `PopupBlockerTabHelper` keeps each blocked pop-up of a tab with an ID, its address and the navigation it would have made, and drops them when the tab's main frame navigates |
| Core | `Page::GetBlockedPopups` lists the ID and the address. `Page::OpenBlockedPopup(id)` calls the helper's `ShowBlockedPopup` with the disposition the page asked for. `PageImpl` observes the helper's list and reports an addition and an opened pop-up as a page state change. A navigation already is one |
| ODK | `Page.blockedPopups` and `openBlockedPopup(_:)` |
| Ody | A toast and an announcement when the count grows, a dot on the Site Controls button, and a section in Site Controls with one row per pop-up and the site's Pop-Ups and Redirects setting |

What that preserves:

- **Blocking.** Nothing about the blocker changed. A row is shown, never
  opened on its own.
- **The gesture.** Opening is the user's press on a row. Chromium then
  navigates as if the page had had a gesture, with the opener's origin as
  initiator and the referrer it would have sent, and gives the pop-up no
  `window.opener`, as Chrome's own bubble does.
- **Where it opens.** The pop-up goes through the same placement as one that
  was not blocked: a new tab beside its opener, or a Little window when the
  page asked for window features. A private window's pop-up opens in that
  private window and its list is its own.
- **Only the address is shown.** The row shows the host and path and the
  full address as its tooltip. Nothing of the blocked page is loaded before
  the press.
- **No stale rows.** The list is read from the helper each time and the
  helper clears it on navigation. An ID that is gone opens nothing. The list
  follows a page that moves to another window, and the toast is raised only
  for the page it is shown over.

Seen on the live engine: a `window.open` without a gesture is listed with
its address, and opening it gives a new foreground tab with the referrer
kept and no opener. A pop-up asked for with window features opened as a
Little window. A click's own pop-up was not blocked. Two late pop-ups were
listed with their IDs, a reload replaced the list and a navigation emptied
it. A repeated or unknown ID did nothing. Allowing the site let its next
pop-up through and blocking it again blocked. A private window listed and
opened its own. The list followed a page torn off into a new window.

One thing seen on the way and left alone: a pop-up that a *hidden* tab opens
while it still holds a recent click is not blocked, the page gets a window
object, and no tab appears for it. From a shown tab the same call opens a
tab. That is the placement of a background page's pop-up, which this phase
did not change.

### A pop-up from a tab out of sight

The author decided on 2026-12-30 that the click is honoured. A page the window
doesn't show opens a page when the open used up the page's user activation,
and the real child becomes a tab of the same window, behind the tab the user
went to. This is Ody's own. Arc's policy callback turns away every open from a
page that isn't among the ones its window shows, whatever the gesture, which
the static read of its binary confirmed. The Arc lab was gone by then, so no
live run backs either side for this case. What Arc does for a shown tab, a
plain or sized pop-up as a tab of the same window, was confirmed live earlier
and is unchanged.

The signal is the `user_gesture` argument of Chromium's
`WebContentsDelegate::AddNewContents`, which Core passes on as
`consumed_user_activation` of `Page::Observer::OnPageDecideNavigationPolicy`
and ODK as the third argument of `Page.navigationPolicy`. For an open that
keeps its opener it is the renderer's answer to consuming the frame's
transient activation in `RenderFrameImpl::CreateNewWindow`. For one that
drops it, `noopener` or a `target=_blank` link, it is the browser's own
consumption in `RenderFrameHostImpl::CreateNewWindow`. It is false for the
other reasons the pop-up blocker lets an open through: a site whose pop-ups
are allowed, the fullscreen and window management allowance and an embedder
bypass. The blocker runs first, in `CanCreateWindow`, so a blocked pop-up
never reaches the question. `OpenURLFromTab` passes false, as
`OpenURLParams::user_gesture` defaults to true for requests the browser
makes itself and consumes nothing.

So an open from a page out of sight is turned away unless the flag is set.
With it set the page is made and placed by the usual rules, and nothing
selects it, reveals its Space or brings a window forward. Two things are
left out for such an opener, both Ody's own: a link ruled to a Little window
opens as a tab, and a link routed to another profile's Space opens there in
the background. Its route is asked from the opener's own Space, not the one
in front, so a link ruled to the Space the user went to still opens there
and in that Space's profile. A review of the change found the Space in front
would have lost that route. This rule was compiled and read, not run, as
the checks below could not set up a second Space.

Checked on a copy of Ody with Core relinked from this branch, through the
Chrome DevTools MCP only, with a page of its own whose button opens the
child 3.2 s after the click and an extension that selects another tab of
the same window 0.8 s after it:

- **Passed.** The sized pop-up, with the MCP stopped before the open and
  with it attached: `window.open` returned a window in 5 to 17 ms, the child
  was fetched with the opener's Referer, had `window.opener`, posted its
  message back, stayed open, and its tab sat after its opener in the same
  window with the selection where the user had put it. Asked to come forward
  by the opener's `window.focus()`, it showed at the window's full size. The
  same for a plain `window.open`. `noopener` and a `target=_blank` link made
  their tab with no opener. A redirected child that closed itself reported
  `closed` to its opener and its tab left.
- **Passed, the controls.** With no click the open was blocked, shown or
  not. A click whose activation had run out by the open, at 6.5 s, was
  blocked. On a site whose pop-ups were allowed, an open with no click from
  the page out of sight got a window that was closed within a second and no
  request for the child, and the same open from the shown page made a
  selected tab. A shown page's sized and plain pop-ups and its new-tab link
  were selected as before and a ⌘-Enter on a link made a background tab.
- **Not run.** The stub, which the MCP cannot drive, so its two buttons were
  only compiled. A pinned opener, whose Peek should wait behind, a split, a
  Little window, a route to another Space or profile, a second Space and an
  incognito window, none of which the MCP can set up.

Two things seen and left alone. The engine's own tab strip names its active
tab as the child's `openerTabId` to an extension when the opener is not the
active one, since Core inserts the page with no source; Ody's sidebar
records the real opener. And an extension's `chrome.tabs.update` with
`active` changes the engine's active tab without Ody selecting it.

A child that is still turned away kept a separate fault under a debugger:
its opener never came back from `window.open`. One run with the MCP attached,
a site with pop-ups allowed and an open with no click from the page out of
sight, stalled the opener, and stopping the MCP did not free it. The
honoured case made no such stall. That change did not touch the wait.
[The wait under a debugger](#the-wait-under-a-debugger) has the cause and
the patch that ended it.

### The wait under a debugger

A child the app turns away is destroyed inside Chromium's
`ShowCreatedWindow`. `PageImpl::AddNewContents` returns without taking the
page when the app's answer is to ignore the open, when the page has no
observer and when the disposition is not one Ody handles.
`WebContentsImpl::ShowCreatedWindow` drops the page the same way for an open
file chooser, a fullscreen it may not leave and a missing delegate.

`RenderFrameHostImpl::CreateNewWindow` fills its reply before that call,
`wait_for_debugger` included. The flag is set whenever a client of the
browser target has asked to attach to new targets by itself, as the Chrome
DevTools MCP does through Puppeteer. So the opener's renderer made the
window and entered the nested loop of
`WebDevToolsAgentImpl::DidShowNewWindow` for a frame the browser no longer
had. Only a debugging session of that renderer ends the loop, and the
frame's own went with the frame. Blink closes a view in a task that may not
run inside the loop, so the orphan stayed, and its compositor kept asking
for a frame sink it could not get. That was the busy renderer and GPU
process.

[Patch 0062](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md)
keeps a weak pointer to the new window's main frame host across
`ShowCreatedWindow` and clears `wait_for_debugger` in the reply when the
host is gone. What it keeps:

- **The signal is the frame the reply names**, not what the call returns. A
  delegate that keeps the page and returns nothing, or returns another page,
  leaves the host alive and the wait as it was.
- **What script sees.** The reply is still a success, so `window.open`
  returns what it returns with no debugger attached: a window that reads
  `closed` within a second.
- **Everything else.** Pop-up blocking, the policy above and a live target's
  attach and resume are untouched. There is no timeout and no session is
  resumed on its behalf.

This is Ody's own. Upstream's `main` had the same lines on 2026-12-30, and
what ArcCore does there was not traced. Core cannot make the change: it
never sees the reply, and turning the open away before Chromium makes the
page would hand the opener `null`.

One case is left as it was. A page destroyed after the reply has gone out,
by a delegate that took it and dropped it later, still leaves its opener
waiting until a client resumes it. Ody turns no pop-up away that way.

Checked on two copies of Ody on Chromium 159.0.8154.113, an official build
relinked with this branch's Core, one without the patch and one with it,
through the Chrome DevTools MCP only. A page of its own on a local server
reported its state itself, and an extension selected another tab of the
same window. Two MCP sessions were on the copy. The one that set a case up
was stopped before the open unless a line says otherwise. The other stayed
attached and sent nothing, so the page's `visibilityState` and user
activation are its own and no command was in flight.

- **Failed without the patch, as before.** Pop-ups allowed for the site, the
  opener out of sight, no click, the second session attached. The page
  reported hidden, without focus or activation, called `window.open` and
  reported nothing more in 30 s. Its renderer held about 73% of a core and
  the GPU process about 89% throughout. Stopping the session did not free
  it. No request for the child reached the server.
- **Passed with the patch.** The same case five times, three as above, one
  with both sessions attached and one as a plain `window.open`. The call
  returned a window in 5 to 8 ms, the script's next lines and its timers
  ran, the window read `closed` at 1 s, no request for the child reached the
  server, no tab was made and the copy's renderers and GPU process stayed
  at or near 0%.
- **Passed, with no debugger.** Both sessions stopped before the open: the
  same results in 8 ms, so a debugger changes nothing the page can see.
- **Passed, live targets.** A shown page's pop-up with no click on the
  allowed site opened as a selected tab with `window.opener`, its message
  back and the opener's Referer, twice. The call took 40 and 43 ms with a
  session attached, against 5 to 8 ms for a dropped child, which fits a
  target that still waits for its session, and the session that stayed
  listed the child. A click's pop-up from a tab the user had left, opened
  3.2 s after the click, became a tab behind with its opener, in 54 ms with
  a session attached and in 8 ms with none. With both sessions attached, a
  shown page's click opened a selected tab in 30 ms, and a plain
  `window.open` after a click and a switch made a tab behind in 38 ms.
- **Passed, blocked opens.** With the site's pop-ups blocked, an open with
  no click returned `null` from a shown page and from one out of sight, and
  so did a click's open after its activation had run out at 6.5 s. A
  `noopener` open with no click from the page out of sight on the allowed
  site returned `null`, as it always does, and made no tab and no request.
- **Passed, the first symptom.** The MCP's `evaluate_script` calling
  `window.open` on a tab out of sight, which once timed out at 8 s,
  returned in 0.3 s. Its script carries a user gesture, so the child was
  kept as a tab behind.
- **Not run.** Chromium's own drops in `ShowCreatedWindow`, a page with no
  observer and a page dropped after the reply, none of which the MCP can
  bring about. Ody's docked DevTools, whose session is on the tab and, by
  the source, sets no such wait. A pinned opener, a split, a Little window,
  a second Space and an incognito window. The stub, which has no engine.
  No stack was sampled from the stalled renderer this time, since a
  relinked build has no symbols. The loop is named from the sample of the
  earlier investigation. The patch was compiled as its one file and linked
  into the framework privately, and the series was applied and exported
  with git alone, so no `scripts/build.sh` ran on it.

In the cases with a click the page still reported focus after its tab was
left. Its `visibilityState` was `hidden` once the session that clicked had
stopped and `visible` while that session stayed attached, which is the
MCP's focus emulation. The extension's tab list showed the tab deselected
each time.

## Infobars

Chrome creates an infobar and nothing shows it, because only Chrome's
`BrowserView` builds the container. Startup infobars are never made, because
Ody starts without Chrome's startup window (patch 0005), and tab sharing has
its own surface (patches 0056 and 0057).

Arc forwards confirm infobars to its app. How the app shows them is not
recorded, so the surface is Ody's own: a banner at the top of the page, in
the [dialogs note](../../features/dialogs/README.md#page-confirmations).

Phase 15 wrote that DevTools asking for a workspace folder was lost with its
infobar. **That was wrong.** In 159 `DevToolsNewPermissionDialog` is on by
default and DevTools asks in a Views dialog of Chrome's, "Let DevTools edit
files?", which Ody's dialog host shows as a window. It was seen on the live
engine, through Sources ▸ Workspace ▸ Connect, and it closes with DevTools.
The infobar is the path with that feature off.

### What is bridged

`PageConfirmations` observes the infobar manager of a page's `WebContents`
and passes on a confirm infobar whose identifier is on its list. It reads
the message and the button labels from Chromium's delegate and changes
neither.

| Kind | Chromium's infobar | Choices | Seen live |
| --- | --- | --- | --- |
| `extensionDebugger` | An extension attached the debugger. Shown on every tab | One button, labelled "Cancel", which detaches. Dismissing detaches too | Yes, in a regular, a Little and a private window |
| `incognitoConnection` | A page in a private window asks to message an extension that cannot run there | Allow, Deny | No. It arises only for a platform app or an extension marked `"incognito": "not_allowed"`, and the run did not reach one |
| `devToolsFolder` | DevTools asks for a folder, with `DevToolsNewPermissionDialog` off | Allow, Deny | Yes, with the feature turned off by a launch argument. Allow connected the folder |

The rules it keeps:

- **The text is Chromium's.** The message names the extension or the folder
  as Chromium wrote it. Ody adds a symbol and an accessibility label for the
  kind and no words to the request.
- **Three answers.** A button calls the delegate's `Accept` or `Cancel`, and
  the close box calls `InfoBarDismissed`. There is no default and nothing is
  granted by waiting, by a navigation or by closing the tab.
- **Once.** Core hands each confirmation a reply that works one time. An
  answer removes the entry before the delegate is called, so a second press
  or a late one finds nothing.
- **It ends with its infobar.** When Chromium removes the infobar, because
  another tab answered, the debugger detached, DevTools closed or the page
  went away, the banner goes without an answer being sent.
- **A page that arrives later gets it.** Chromium adds the extension
  debugger's infobar to a tab as it joins a window, before Ody's page has
  its delegate. `ODYPage` keeps the confirmations that are open and hands
  them to a delegate when one is set, and the live page ignores an
  identifier it already lists. Without this a tab or a private window
  opened while a debugger was attached had no banner. Found in review.
- **It moves with the page.** A page handed to another window keeps its
  `WebContents` and its confirmations. A discard gives the page a new
  `WebContents`: the old one's confirmations close and the new one's are
  read.
- **No second surface.** Permission requests, tab sharing and the DevTools
  dialog keep their own. An infobar not on the list is not shown.

Seen on the live engine with a test extension: the banner's entry appeared
on every page with Chromium's message, survived a tear-off, ended on a
closed tab without touching the others, and an answer on one page closed
all of them with the extension told `canceled_by_user`. Dismissing did the
same. A tab and a private window opened while the debugger was attached
each had one entry, where before the review fix they had none, and the
button on the later tab closed every entry and answered once. On the stub a confirmation appears, follows a tear-off and is
answered once.

### What is not bridged

By reading the pinned source. `CentralizedInfoBarFramework`, which moves
infobars to a manager of the browser window, is off by default in 159. When
upstream turns it on the bridge has to observe that manager instead.

| Infobar | In Ody |
| --- | --- |
| Automation, Chrome for Testing, default browser, Google API keys, obsolete system, OS encryption, launch at startup, session restore, default PDF viewer, bad flags, updater promotion | Never created: they belong to Chrome's startup |
| Link capturing, blocked web app migration | Never created: no installed web apps |
| Alternate navigation, collected cookies, JavaScript optimization | Never created: raised by Chrome's omnibox, site data dialog and page action |
| Translate | Never created: the manager declines first |
| Tab sharing | Has its own surface |
| Remote debugging is on ("…controlled by automated test software") | Created and dropped. A notice with a link to `chrome://inspect` |
| DevTools shares a process with the page | Created and dropped. A notice |
| A theme was installed | Created and dropped. Its Undo is lost |
| An extension failed to install | Created and dropped. A notice |
| "Reload to apply your updated settings" after a permission change | Created and dropped. Ody's Site Controls offer Reload Page after a change made there |
| The identity API's sign-in tab notice | Created and dropped. A notice |
| Known interception disclosure | Created and dropped. A notice |

A dropped notice loses information and no answer. Whether any of them gets
a place is listed under [Open decisions](#open-decisions).

## Translate

Chrome's translate manager declines every page before any UI, because Ody
has no Google API key. A translate surface needs that key first. Deferred.

## Autofill popup while obscured

ArcCore has its own `arc/browser/ui/autofill_popup_view.cc`, with the log
line "Blocked keyboard interaction with an obscured autofill popup". What
it treats as obscured is unknown.

Ody shows Chrome's popup with upstream's guards. A suggestion is not
accepted in the first 500 ms after the popup appears, by pointer or by key.
The popup hides when it overlaps a picture-in-picture window, and Ody's
picture-in-picture window reports its bounds to that check. On desktop
upstream passes `was_obscured = false` when a row is accepted. Upstream's
general answer, `EnableInputProtection`, is off by default in 159.

No change. Ody picks up upstream's input protection when upstream turns it
on.

## GPU sandbox rule

ArcCore's GPU sandbox profile has one rule upstream's lacks: it may issue a
read extension for the path `/` on every macOS version. Upstream allows the
broader form only on macOS 14, and only when the app runs from `/Volumes/`.
The reason for Arc's rule is unknown.

Ody's GPU profile is upstream's, and it stays that way. The comparison read
the profiles compiled into each engine and changed nothing.

## Factories defined in Core

Four patches let `//ody` replace a piece of Chrome's browser UI through a
setter. Chrome kept its own definition as the fallback, so the linker kept
the Views window, prompts and dialogs behind it, though Ody never built one.
The trial gives the four the form patches 0022, 0037, 0040, 0041 and 0054
already have: Chrome's file or target leaves the build and Core defines the
function, as ArcCore does.

| Patch | Leaves Chrome's build | Core defines |
| --- | --- | --- |
| 0003 | `//chrome/browser/ui/views/frame:browser_window_factory` | `BrowserWindow::CreateBrowserWindow` and both `BrowserWindow::FromBrowser` overloads |
| 0004 | `permission_prompt_factory.cc` | `CreatePermissionPrompt`, `CreatePermissionPromptContentScrim` and `ShouldShowPermissionPromptEvenIfOmniboxEditedOrEmpty` |
| 0008 | `//chrome/browser/ui/views:javascript_tab_modal_dialog_view_views` | `JavaScriptTabModalDialogManagerDelegateDesktop::CreateNewDialog` |
| 0010 | `//chrome/browser/ui/views/extensions:extension_install_dialog_view_impl` and `extension_uninstall_dialog_impl.cc` | `ExtensionInstallPrompt::GetDefaultShowDialogCallback` and `extensions::ExtensionUninstallDialog::Create` |

Core's classes behind these definitions did not change. Patches 0007 and
0009 keep the setter form and were left out of the trial.

Three of the definitions rest on a reading and not on a call that ran:

- **`FromBrowser`.** Chrome's two overloads looked for a `BrowserView`, then
  a `WebUIBrowserWindow`, then returned the browser's own window. Ody's
  window is neither, so Core returns the browser's window directly.
- **The content scrim.** Only Chrome's embedded permission prompt asks for
  it, and that prompt is no longer built. Core's definition returns nothing.
- **The omnibox helper.** Its callers are Chrome's own prompt factory and
  its WebUI location bar. Core repeats Chrome's rule so the link holds.

### What it saved

One incremental build of the arm64 `out/Official` framework, from the same
checkout and the same `args.gn` as the baseline it is compared with. The
baseline was kept aside, with its symbols, before the build.

| Framework executable | Before | After | Change |
| --- | --- | --- | --- |
| File | 258,132,000 | 255,275,360 | −2,856,640 bytes, −2.724 MiB, −1.107% |
| `__TEXT` segment | 242,335,744 | 240,058,368 | −2,277,376 bytes, −2.172 MiB, −0.940% |
| `__TEXT,__text` | 220,343,992 | 218,164,484 | −2,179,508 bytes, −2.079 MiB, −0.989% |
| `__DATA_CONST` segment | 12,419,072 | 11,862,016 | −557,056 bytes, −0.531 MiB, −4.485% |
| `__DATA` segment | 2,949,120 | 2,949,120 | 0 |
| `__LINKEDIT` segment | 2,228,224 | 2,195,456 | −32,768 bytes |

The framework bundle went from 369,929,736 to 367,073,096 bytes, the same
2,856,640 bytes, which is 0.772% of it. No other file in it changed size.

The symbols say where the code went. 13,694 function names left
`__TEXT,__text` with 2,207,240 bytes, and 313 new ones came with 48,120.

| Class | Functions | Bytes | Constructor |
| --- | --- | --- | --- |
| `BrowserView` | 400 → 49 | 78,960 → 7,240 | gone, with the virtual table |
| `ToolbarView` | 181 → 1 | 35,108 → 12 | gone, with the virtual table |
| `TabStrip` | 322 → 0 | 35,980 → 0 | gone |
| `BrowserWidget` | 43 → 4 | 9,412 → 3,232 | gone, with the virtual table |
| `WebUIBrowserWindow` | 154 → 9 | 10,088 → 1,144 | gone, with the virtual table |
| `LocationBarView` | 234 → 232 | 44,136 → 43,288 | one of two stays |
| The Views tab-modal dialog, both extension dialogs, the bubble, chip, quiet, embedded and exclusive-access prompts and the scrim | all → 0 | 25,632 → 0 | gone |

Tab dragging, the tab container, the WebUI toolbar and the extensions
toolbar went with them. Strings that hold a `chrome/browser/ui/views/` path
fell from 900 to 654. A path string counts a file that left a `CHECK` or a
trace name behind, so it is a sign and not a measure.

### What still links

The saving is about 1% because most of Chrome's Views UI is reached from
places other than the four factories.

- **`BrowserView` lookups.** 97 functions still call
  `BrowserView::GetBrowserViewForBrowser` and 13 call
  `GetBrowserViewForNativeWindow`, among them the location bar, the omnibox
  popup, the feature promos and the Cast dialogs. They hold the 49 small
  `BrowserView` functions that remain. None of them constructs a
  `BrowserView`: the class has no constructor and no virtual table left.
- **`LocationBarView` and `OmniboxViewViews`.** Whole, with their
  constructors. `PresentationReceiverWindowView::Init` builds the location
  bar, which builds the omnibox view.
- **`SadTabView` and `SadTabController`.** Unchanged, behind patch 0007's
  fallback, with the lookup of a page's contents view they use.
- **`AppMenu`, `DownloadToolbarUIController`, `BookmarkBarView` and
  `BrowserFrameViewMac`.** `WebUIBrowserPageHandler::OpenAppMenu` builds the
  app menu and `BrowserWindowFeatures::InitPostWindowConstruction` builds
  the download controller. The last two kept their virtual tables and have
  no constructor symbol of their own left.
- **Permission bubble views.** The prompt classes are gone. The bubble's
  base, one-origin and two-origin views and the chip view stay at their
  size, and the chip controller stays, smaller.

### How the trial was checked

- **Series.** `scripts/patches.sh export` and `status` report the three
  series in step. By `git patch-id`, positions 3, 4, 8 and 10 are the only
  ones that differ from the series before. 0040, 0041 and 0054 touch the
  same files and each has one changed `index` line.
- **Live, against a control.** Two renamed scratch copies of the app, one on
  the new framework and one on the baseline framework, each with its own
  data directory, the mock keychain and pages from a local server. Every
  page interaction was a Chrome DevTools MCP tool call, and the same script
  ran on both. A test extension, given at launch, made the `chrome.*` calls.
  The two copies gave the same results.
- **Stub.** Not run. Nothing the stub builds from changed.

| Flow | Result | What ran |
| --- | --- | --- |
| Window creation | Passed | The window made at launch, with its size and tabs. `chrome.windows.create` for a normal and a pop-up window. A pop-up a page opens with `window.open`. `chrome.windows.remove`. |
| Permission prompt | Passed up to the answer | A geolocation request stays pending, Chromium records one `Permissions.Prompt.Shown` with the disposition Core's prompt reports, and a reload ends it as ignored. |
| JavaScript dialogs | Passed, answered by the MCP | `alert`, `confirm` accepted and dismissed, `prompt` with typed text and dismissed, a `confirm` from a cross-origin frame, and a `confirm` and a `prompt` held open for 2.5 s before the answer. A "Leave site?" dismissed and accepted. |
| Extension install | Passed up to the answer | The Chrome Web Store's button raises the request and the store shows its install as processing. Closing the tab that asked declines it and nothing is installed. `chrome.permissions.request` is declined at once, as Core declines every prompt that is not an install. |
| Extension uninstall | Passed up to the answer | `chrome.management.uninstall` with its confirmation stays pending. When the extension removes itself, the request closes and the call is rejected as cancelled. |

Not verified:

- **Ody's own buttons.** The prompts and dialogs are native surfaces, no
  part of a page, so the MCP cannot press Allow, Block, Add or Uninstall or
  the buttons of a JavaScript dialog. Accepting a permission, an install and
  an uninstall did not run.
- **A window the app makes on a command.** New Window is a native command.
- **The scrim and the omnibox helper.** Nothing in Ody reaches them.
- **One early session.** In the first session on the new framework the MCP
  stopped answering each time a page opened a pop-up. After a relaunch on a
  fresh data directory the same steps passed three times, as they did on the
  baseline, and the hang did not come back. Its cause was not found.

## How it was checked

- **Build.** The worktree has its own Chromium checkout and output, cloned
  copy-on-write from the built one. `scripts/patches.sh status` reports the
  three series in step, and `scripts/build.sh` built the baseline and the
  changed engine there.
- **Reading.** Certificate Transparency's readers, the autofill guards, the
  dialog paths and the sandbox profiles.
- **In process.** A renamed scratch copy of the app ran on each engine with
  its own data directory, the mock keychain and pages from a local server.
  A temporary probe, never committed, called the text input client, answered
  the permission request and read the app's windows and delivered
  notifications. The pages reported what they saw to the server.
- **Real input.** None. No pointer or keyboard event was sent to a page, so
  the text insertion check shows the engine's selection state and not typed
  text.

The engine completeness phase added a fourth kind of evidence and kept it
apart from the others:

- **Through the Chrome DevTools MCP.** Its command-line client attached to
  the scratch copy's debugging port and every page interaction was one of
  its tool calls: clicks, typed text, keys, script in a page, the answer to
  a "Leave site?", an extension install and Ody's own DevTools. It
  dispatches input inside the engine, so it is not a native pointer or key.
- **What it cannot reach.** Ody's native surfaces are no part of a page. The
  toast, the dot, the Site Controls section and the confirmation banner were
  not looked at or pressed in a run, and nothing else was used in its place.
  What was checked is the state they draw from and the engine calls their
  buttons make, through the probe. Their look and their native clicks are
  unverified, on the live engine and on the stub.
- **Traps.** An extension the MCP installs lands in Chromium's `Default`
  profile, which holds no Ody window, so the test extension was given at
  launch with `--load-extension`. A script the MCP evaluates carries a user gesture, so a pop-up
  it opens is not blocked: the blocked ones came from the page's own timers.
  Attaching puts a debugger on every page and loads discarded tabs, so
  discards were asked with it stopped.

## Open decisions

- **Certificate Transparency.** Whether Ody turns enforcement on, as Arc
  does. [What enforcement needs](#what-enforcement-needs) lists the steps
  and [who each waits on](#who-each-step-waits-on). The first is the
  author's contact with Chrome's CT team.
- **Blocked pop-ups.** The surface is built as Ody's own design and has not
  been looked at by the author.
- **Infobars.** The banner is Ody's own design and has not been looked at
  either. Whether a dropped notice, the remote debugging one first, should
  be shown. Whether `devToolsFolder` stays while upstream's dialog is the
  default.
