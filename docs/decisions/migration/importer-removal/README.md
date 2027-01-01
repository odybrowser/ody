# Removing the legacy importer

Ody's own plan, written on 2027-01-01. Nothing here is done yet.

Ody 1.0.1 and earlier kept the sidebar in `sidebar.json` and `windows.json`.
Ody 1.1.0, released on 2026-12-27, keeps it in databases under `Storage/`.
The legacy importer in `Features/LegacyImport/macOS/` reads the old files
once, on the first launch after an update, and writes the first generation.
It is about 1,770 lines in 22 files and was never meant to stay.

## Before removing it

- [ ] **Wait.** Not before 2027-02-01, about a month after the first release
      with the importer.
- [ ] **Check that no install still needs it.** An install needs it until
      1.1.0 or later has imported its files, which leaves
      `Storage/selection.json` in the data directory. From then on the
      importer never runs for it again. A launch is not enough: an import
      that was refused because `sidebar.json` or `windows.json` could not be
      read selects nothing, and the next launch tries again.
- [ ] **Decide what a build without the importer does when it finds only
      `sidebar.json`.** An update goes straight from the installed version to
      the newest one. Without a decision, such an install opens with an empty
      sidebar and its old files untouched. The alternative is an alert that
      asks the user to install 1.3.0 first.
- [ ] **Decide what happens to the old files.** The importer leaves
      `sidebar.json`, `windows.json`, `StorableSessionRestorationData.json`
      and the dated `sidebar.<date>.json` copies in the data directory, byte
      for byte. They can stay, or a later release can delete them.

## Remove

Paths start at `ui/Sources/`.

- [ ] `Ody/Features/LegacyImport/`, the whole folder, and its
      `"LegacyImport/macOS"` entry in `ui/Package.swift`. This takes
      `LegacyGitHubFolder`, the old shape of a GitHub Live Folder, with it.
- [ ] `Ody/Features/Application/macOS/ImportedPreferences.swift` and the
      block in `ApplicationLaunch.open` that reads `lastImport()`, names the
      imported profiles and seeds the preferences.
- [ ] `OdyPersistence/Application/ApplicationDatabase+LegacyImport.swift` and
      `LegacyImportRecords.swift`: `recordImport`, `lastImport` and the
      `Legacy` records they carry.
- [ ] In `Ody/Features/Storage/macOS/BrowserStorage+Launch.swift`: the
      `LegacySource.isPresent` branch of `select`, the `LegacyImportFailure`
      catch and the `importRefused` outcome.
- [ ] In `Ody/Features/Application/macOS/ApplicationLaunch+Refusal.swift`:
      the `LegacyRecovery.points` choice. `StorageRecovery.points` stays.
- [ ] `StorageLaunch.migrated` and `EnrollmentEvidence.Storage.migrated` in
      `Ody/Features/Analytics/AppRelease.swift`. No launch can migrate any
      more.
- [ ] `LittleBrowserDownloads` in
      `Ody/Features/LittleOdy/macOS/LittleBrowserDownloads.swift`. Only the
      importer decodes it, as the downloads of a saved Little Ody window.
      `DownloadData` in the same file stays, the downloads tray shows it.
      Then check whether `DownloadData` and `LittleBrowserSession` still need
      `Codable`. Nothing else encodes or decodes them.
- [ ] The `legacy_mapping` and `legacy_unplaced` names in
      `ApplicationDatabase.counts()`, in
      `OdyPersistence/Application/ApplicationDatabase.swift`. The counts go
      into a backup's manifest and nothing reads them.

## Keep

- **The `legacy_import`, `legacy_mapping`, `legacy_attribute` and
  `legacy_unplaced` tables** in `OdyPersistence/Schema/ApplicationSchema.swift`.
  Each stored version must still open, so a migration is never edited.
  Dropping the tables would take a new schema version, which makes every
  earlier build refuse the data.
- **`GenerationManifest.Origin.legacyImport`.** The manifest of every
  imported install holds this value and must still decode.
- **`PendingImport`.** Despite its name, a first launch and a restore use it
  too.
- **`ImportedSpacesPreferences`.** The import from other browsers uses it.
- **The `appliedLegacyImport` preference** needs no cleanup. Nothing reads it
  once `ImportedPreferences` is gone.

## Update the notes

- [ ] The [cleanup checklist](../cleanup/README.md): move the importer's rows
      out of "Kept on purpose" and record the removal.
- [ ] [Storage](../../../features/storage/README.md): the owner table and
      "Importing the legacy files".
- [ ] [Architecture checks](../../../architecture/checks/README.md), which
      names `LegacyImport/` as a folder with only Mac code.
- [ ] `CONTRIBUTING.md`, where it says a release keeps `sidebar.json` and
      describes an upgrade test from a legacy build.
- [ ] Search the rest of `docs/` for `Legacy`, `sidebar.json` and `legacy_`.
      About twenty notes mention the importer in passing, among them startup,
      the tab model, saved state, profiles and usage data.

## Verify

- [ ] Both products build and `scripts/check_architecture.py` passes.
- [ ] `git grep -E "Legacy[A-Z]|sidebar\.json" -- ui` finds only what the
      Keep list names.
- [ ] A new data directory opens with its first Space.
- [ ] A data directory that 1.1.0 or later imported opens with the same
      Spaces, folders and tabs, and one of its backups restores.
- [ ] A data directory with only the old files does what was decided above,
      and the old files are unchanged unless deleting them was the decision.

## Not part of this

Other code that serves an install of an earlier version. None of it belongs
to the move from `sidebar.json` to the databases, and each needs its own
decision.

- **The rename from Oa.** The `OA_` forms of the environment variables, the
  `Oa` data directory, the preferences taken over from `org.oa.Oa` by
  `AppEngine.migrateDefaults`, and the `Oa-` profile directory prefix in
  `core/browser/profile_services.cc`.
- **The one-time window reopening.** `ApplicationDelegate.restoreWindows`
  opens the saved windows itself when AppKit has restored none and the
  `restoresWindowsThroughAppKit` preference is not set, then sets it. It
  dates from 0.1.0 and still reopens the windows on the first launch after
  the rename.
- **The older `command-bar.json`.** `CommandBarPicks.init` falls back to a
  plain dictionary of picks, a shape from before 0.1.0.
