# Feature migrations

> **Migration record.** These are the original briefs. See [Feature owners](../../../features/feature-owners/README.md) for the implementation.

Each feature can move when its dependencies land. Assign one owner per feature and
coordinate changes to shared callers.

Use the [feature inventory](../../../features/README.md) to find current behavior.
Apply the [platform split](../../feature-folders/README.md) and [controller
contracts](../../controllers/README.md) to every feature. Keep adapters narrow and
record when each one can be removed.

## 25 · Space editor and themes

**5–9 engineer-days** · After 06, 09 · High reasoning

**Scope** — SpaceCreation, WindowTheme, SpaceStyleEditor, Space menus

Separate portable theme values and editing from swatches, color conversion, gestures
and native menus.

**Verify** — Switch Spaces while editing, undo a theme and compare native appearance
in light and dark modes.

## 26 · Command bar

**4–7 engineer-days** · After 07, 09 · High reasoning

**Scope** — CommandBar, ranking, actions, autocomplete

Move ranking and query cancellation to shared code. Keep icons, text input, input
methods and animation on macOS.

**Verify** — Check empty and typed results, late responses, profile switching and
one entry per split.

## 27 · Menus, routing and switcher

**4–7 engineer-days** · After 19, 26 · High reasoning

**Scope** — MainMenu, KeyBindings, LinkRouting, ModalItemSwitcher

Share command targeting and eligibility. Keep native responders, menu validation and
hotkey capture local.

**Verify** — Verify page-first shortcuts, menu availability, external links and
selection across windows.

## 28 · Peek

**4–7 engineer-days** · After 08, 20 · Extra high reasoning

**Scope** — PeekView, PeekTransition and Archive preview

Bind previews to their source and context. Preserve the Archive record until
reopening succeeds. Recreate across profiles.

**Verify** — Expand a preview from a different profile, cancel close and try to
restore while another Peek is present.

## 29 · Little Ody

**4–7 engineer-days** · After 12, 20 · High reasoning

**Scope** — LittleBrowser windows, popups and tray

Reuse the runtime with a dedicated auxiliary presentation. Retain native hotkeys and
popup geometry.

**Verify** — Open an engine popup, move it to a regular window, close it early and
verify update restart behavior.

## 30 · Navigation and page tools

**5–9 engineer-days** · After 19 · High reasoning

**Scope** — Address controls, PageToolbar, Find, zoom and site controls

Resolve the focused destination, including Peek. Keep native field and color
sampling logic isolated.

**Verify** — Exercise split back and forward navigation, find, zoom and site
controls after switching panes.

## 31 · Dialogs and permission requests

**4–6 engineer-days** · After 11 · Extra high reasoning

**Scope** — Page dialogs, permissions, save prompts and web dialogs

Keep one answer owner per request. Route presentation to the current holder and
handle invalidation explicitly.

**Verify** — Move a page while a request is pending. Verify one response and no
abandoned prompt.

## 32 · Extensions and DevTools

**4–7 engineer-days** · After 11, 20 · High reasoning

**Scope** — Extension actions, popups, developer tools and side panels

Route context and page operations through the matching browser. Keep native tool
windows and popup views local.

**Verify** — Change profiles with an extension open. Exercise docked and undocked
tools and page closure.

## 33 · Profiles and settings

**4–7 engineer-days** · After 06, 09 · High reasoning

**Scope** — Settings, profile dialogs, blocker and search preferences

Split preference policy from native controls. Apply edits at the correct scope.
Protect profiles involved in pending moves. Keep destructive paths disabled until
the transfer checks are wired.

**Verify** — Edit two profiles and verify isolation. Confirm the final profile and
pending moves are protected.

## 34 · Import and profile migration

**5–9 engineer-days** · After 15, 17, 33 · Extra high reasoning

**Scope** — Arc and browser imports, profile history and pending import records

Translate imported data into the new model. Keep permission flows and file access
native. Preserve separate live and stub recovery records.

**Verify** — Interrupt a synthetic import and resume. Validate split order,
Favorites, duplicate handling and profile routing.

## 35 · Mail, calendar and live folders

**5–10 engineer-days** · After 07, 10, 22 · High reasoning

**Scope** — Sidebar previews, account clients, calendar and GitHub folders

Scope refresh work by profile and destination. Isolate credential storage and
authentication presentation. Avoid retaining removed folders.

**Verify** — Use disposable fixtures. Cancel sign-in and switch profiles
mid-refresh. Ignore stale callbacks.

## 36 · Media and capture

**6–11 engineer-days** · After 11, 20 · High reasoning

**Scope** — Media controls, picture-in-picture, capture and annotations

Split media targeting and capture intent from playback panels, drawing, native
previews and screen coordinates.

**Verify** — Check PiP, fullscreen, annotation and session cancellation across tab
changes and handoffs.

## 37 · Updates and preferences

**3–6 engineer-days** · After 02 · High reasoning

**Scope** — SoftwareUpdate, updater client, banners and MacLifecycle

Isolate Sparkle behind the existing client. Keep update state and relaunch policy
shareable. Connect quit through the coordinator when available.

**Verify** — Exercise simulated update, postponement and cancelled relaunch. Do not
publish an update.

## 38 · Native primitives

**2–4 engineer-days** · After 01 · High reasoning

**Scope** — ARCUI, tooltips, toasts and native window controls

Move reusable macOS controls into explicit platform folders. Pass only required
actions. Extract portable message values.

**Verify** — Verify pointer hit regions, drag behavior, shortcut hints and reduced
motion.

Return to the [migration plan](../README.md).
