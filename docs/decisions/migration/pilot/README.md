# Pilot and foundations

> **Migration record.** These are the original briefs. See [Downloads](../../../features/downloads/README.md) for the implementation.

Keep legacy storage authoritative. Prove the folder convention and one real feature
before broad extraction.

Start in `ui/Package.swift`, `ui/Sources/Ody/ApplicationDelegate.swift` and
`ui/Sources/Ody/DownloadsStore.swift`. Use the [folder
rules](../../feature-folders/README.md) and [controller
example](../../controllers/README.md#example--downloads). Keep the [Downloads
interactions](../../../features/downloads/README.md) intact.

## 01 · Feature folders and targets

**3–5 engineer-days** · No prerequisites · High reasoning

**Scope** — UI manifest, agent rules, application entry points

Compile a shared Downloads value from the feature parent and a native consumer from
`macOS/`. Keep the existing app and resource bundle working. Verify the source
conventions on the touched files.

**Verify** — Build both products. Inspect target membership and load a bundled theme
and icon.

## 02 · Controller lifetime and injection

**2–4 engineer-days** · After 01 · High reasoning

**Scope** — Application startup and Downloads dependencies

Pass scoped capabilities from the app root. Introduce owned cancellation only where
the pilot needs it. Keep one download listener per required scope.

**Verify** — Open and dismiss a flyout repeatedly. Confirm callbacks stop at
teardown and no action runs twice.

## 03 · Downloads ownership

**2–4 engineer-days** · After 02 · High reasoning

**Scope** — DownloadsStore, profile queries, ODK download adapter

Keep existing download history and move filtering, progress and open-on-finish into
the application controller. Replace direct sidebar access with a profile query.

**Verify** — Check regular and private lists, progress and cancellation. A missing
profile must stay missing.

## 04 · Flyout and Library pilot

**2–4 engineer-days** · After 03 · High reasoning

**Scope** — DownloadsFlyout, LibraryView, MediaLibrary, download preview

Feed the native flyout and Library from shared projections. Preserve mixed captures
and downloads. Leave the Archive query behind an adapter until the new store is
ready.

**Verify** — Close one of two windows during a download. Check progress, Quick Look
dismissal and one open-on-finish. Re-estimate remaining work.

Return to the [migration plan](../README.md).
