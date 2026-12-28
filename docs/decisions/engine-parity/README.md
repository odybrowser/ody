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

Nothing else changed. Certificate Transparency, blocked pop-ups and infobars
each need a decision from the author, listed under
[Open decisions](#open-decisions).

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
| [Certificate Transparency](#certificate-transparency) | Gap, the author's decision | Not evaluated today, which is upstream's default for an embedder. Unchanged |
| [Notifications](#notifications) | Match | Permission, delivery, close, click and private windows work |
| [HTTP authentication, external protocol, unresponsive page](#prompts-chrome-shows) | Match | Chrome's own dialogs show. Unchanged |
| [Blocked pop-ups](#blocked-pop-ups) | Difference, with a gap deferred | Ody blocks and Arc does not. Ody tells the user nothing |
| [Infobars](#infobars) | Gap, deferred | Created and never shown |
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
gesture gets `null`, in regular and private windows. Nothing tells the user,
and the only way to let a site through is Pop-Ups and Redirects in the
site's settings.

Arc does not block these. A live run found a pop-up from a visible tab
opens with no indicator, and Arc's Site Control Center carries the string
"Popup blocking is not supported in Arc." Following Arc here would remove a
protection Ody has, so the blocker stays.

A blocked-pop-up indicator would be Ody's own design. It is deferred to a
slice of its own: Core reads `PopupBlockerTabHelper`, and the UI needs a
place for the indicator and a way to open what was blocked.

## Infobars

Chrome creates an infobar and nothing shows it, because only Chrome's
`BrowserView` builds the container. Startup infobars are never made, because
Ody starts without Chrome's startup window (patch 0005), and tab sharing has
its own surface (patches 0056 and 0057). What
still reaches a dropped infobar: an extension attaching the debugger, remote
debugging, an installed theme, and DevTools asking for access to a workspace
folder, whose answer then never arrives.

Arc forwards confirm infobars to its app. How the app shows them is not
recorded. Deferred to a slice of its own, which needs that look or a design
of Ody's own.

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

## Open decisions

- **Certificate Transparency.** Whether Ody turns enforcement on, as Arc
  does, after the contact upstream asks for.
- **Blocked pop-ups.** Whether Ody shows that a pop-up was blocked, and
  where.
- **Infobars.** How Ody shows a confirm infobar.
