# Import

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Ody imports Arc's sidebar and the bookmarks, history and passwords of Arc,
Chrome and the other browsers the engine reads. The sheets and their order
are Arc's.

## Where it lives

- `Features/Import/` holds the imported tree, the selection and its rules,
  the placement of each Space and profile, the translation of a placement
  into tab edits per context, and the recovery rules for an import cut
  short.
- `Features/Import/macOS/` holds `ImportController`, the one writer of the
  pending profile and history records, the readers of Arc's files and the
  views.
- `Features/Import/macOS/StoreImportHost.swift` takes a backup and applies
  the placement to the stores through `ImportTranslation`. The import counts
  as saved only once the storage has flushed. If a step is rejected or the
  flush fails, `ImportTranslation.revert` removes the Spaces it added and the
  Favorites it placed in the Spaces that were already there, so the stores
  match the message that the sidebar hasn't changed and the history jobs
  that were dropped with it.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Import rules

From `ImportFeature/BrowserImport.swift`, which is gone. Its members are in `Features/Import/ImportSelection.swift`, `Features/Import/ImportRecovery.swift`, `Features/Import/macOS/ArcImportRun.swift`.

- **`BrowserImport.Result.importingHistory`**: The engine reads and writes history. Only start after the sidebar commits, and retry just what failed.
- **`BrowserImport.destination`**: Restoring a sidebar leaves its newer Profiles in the engine without a Favorites root.

Decided after the move:

- **`ImportHost.stage`**: Takes the window the import sheet is on. Unpinned tabs go to that window's list, as an import started in the front window shows its tabs there; before, they went to the oldest regular window. Pins and Favorites stay shared. A window that closed before staging refuses the import with the save error, Ody's own.

### Import views and native code

From `ImportFeature/ArcMarkdown.swift`, now `Features/Import/macOS/ArcMarkdown.swift`.

- **`ArcMarkdown`**: A Markdown export doesn't identify shared Profiles. Keep each Space separate until the user chooses a destination.

From `ImportFeature/ArcSidebar.swift`, now `Features/Import/macOS/ArcSidebar.swift`.

- **`ArcImport.History.profile`**: The sidebar names the folder, so keep it inside Arc's user data, and on the profile the dialog showed.
- **`ArcImport.read`**, at `reader.isInstalled = url.standardizedFileURL == sidebar.standardizedFileURL`: A saved sidebar can describe a different Mac or an older owner of the same profile directory.
- **`ArcSidebar.pairs`**: Arc encodes ordered dictionaries as alternating keys and values, including non-UUID keys.

From `ImportFeature/BrowserImportView.swift`, now `Features/Import/macOS/BrowserImportView+Spaces.swift`.

- **`BrowserImportView.succeed`**: Closes the sheet as `dismiss` and shows Arc's toast.
- **`BrowserImportView.sources`**: Nil until the engine has listed them.
- **`BrowserImportView..profile`**, at `step =`: As Arc: asked for only when the probe finds Safari's files out of reach.
- **`BrowserImportView.found`**: As Arc's cards were seen: Chrome, Firefox, Safari, Dia, where the engine lists Safari before Firefox. By importer type is LIKELY the rule: Edge and Brave weren't seen there.
- **`BrowserImportView.unfinished`**: Ody's own step: Arc has no retry for history that did not finish.

From `ImportFeature/FullDiskAccessAuthorizer.swift`, now `Features/Import/macOS/FullDiskAccessAuthorizer.swift`.

- **`FullDiskAccessAuthorizer`**: Arc's `FullDiskAccessAuthorizer`.
- **`FullDiskAccessAuthorizer.isAuthorized`**: Arc's probe, since macOS has no call for it: the first of these files that exists is read, and its bytes coming back mean access. None to read counts as no access.
- **`FullDiskAccessAuthorizer.openSystemSettings`**: macOS has no request for Full Disk Access either: the user turns the app on in this pane.

From `ImportFeature/FullDiskAccessView.swift`, now `Features/Import/macOS/FullDiskAccessView.swift`.

- **`FullDiskAccessView`**: Arc's "Import from Safari" sheet, shown when macOS keeps Safari's files from the app. It opens System Settings at Full Disk Access and watches for the grant. Ody's own, where Arc's button wasn't tried: Restart relaunches the app, and the import starts over from the menu.
- **`FullDiskAccessView.body`**, at `while !Task.isCancelled {`: Arc's `FullDiskAccessTimerID`. Its interval is unknown: a second is Ody's own.
- **`FullDiskAccessIllustration`**: Ody's own drawing in the frame of Arc's screenshot of System Settings: the Full Disk Access list with Ody switched on, and Arc's callout under it.
- **`FullDiskAccessIllustration.body`**, at `Path { path in`: From the list's + to the callout.

From `ImportFeature/ImportHistory.swift`, now `Features/Import/macOS/ImportHistory.swift`.

- **`ImportHistory.Job.source`**: An Arc profile, found again through its sidebar at each run.
- **`ImportHistory.Job.profile`**: Another browser's profile.
- **`ImportHistory.running`**: Destinations the engine is writing history into, which must not be deleted meanwhile.
- **`ImportHistory.commit`**: A new Space's UUID proves that the atomic sidebar write happened, even for an existing destination.
- **`ImportHistory.add`**: For an import that leaves the sidebar as it is.
- **`ImportHistory.kept`**: Ody's own: a new import of a browser profile into a destination takes the place of what an earlier one of the same two still owed, which a retry would then bring a second time. The profile is told by its browser and folder: its name and what it holds can change between the two.
- **`ImportHistory.run`**: Has the engine import `categories` into `destination` and returns those that ended without an error, and those the importer was kept from: a file of Safari's that macOS withholds, a profile Firefox holds the lock of. What `job` still owed is saved as each of its categories ends.
- **`ImportHistory.pattern`**: The Arc app's pattern for the engine's text about Safari's files, and the engine's text for a locked Firefox profile.
- **`ImportHistory.flush`**: A marker left on disk would drop a committed job once its Space is deleted, so try again before the next sidebar save.
- **`ImportHistory.keep`**: The engine adds every visit it reads, so a finished category must never run again, even if this save fails.

From `ImportFeature/ImportProfiles.swift`, now `Features/Import/macOS/ImportProfiles.swift`.

- **`ImportProfiles.rollback`**: The atomic sidebar write decides ownership, even if the app stopped before removing the record.
- **`ImportProfiles.prepareForRestore`**: Restoring can remove the only evidence of a committed import, even when switching engines.

From `ImportFeature/SafariPasswordsView.swift`, now `Features/Import/macOS/SafariPasswordsView.swift`.

- **`SafariPasswordsView`**: Arc's "Stay logged in" sheet, which ends a Safari import: the steps to export Safari's passwords, and a target that takes the exported CSV and imports it at once. The prompt to delete the file that Arc has words for never showed there and isn't here. Ody's own, where Arc wasn't observed: a file that brought nothing turns the target red with the reason and the target takes another, and one that came leaves the target done. Done and Maybe Later wait for a file that is coming, and end as ✕ after one that brought nothing.
- **`SafariPasswordsView.dismiss`**: For ✕, which Ody's own rule ends with no toast.
- **`PasswordsImportResult.failure`**: Ody's own words: Arc's for a file it can't take aren't known.
- **`SafariExportWords`**: The words the sheet's steps and the drawing's callouts share, spaced as Arc's.
- **`SafariPasswordsExportIllustration`**: Ody's own drawing in the frame of Arc's screenshot of Safari: Arc's three callouts, on Safari's menu and on the Passwords pane of its Settings.
- **`SafariPasswordsExportIllustration.body`**, at `Path { path in`: From each callout to what it names: Settings… in the menu, the pane's tab, the export item.
- **`SafariPasswordsExportIllustration.callout`**, at `SafariExportStep(number: number, size: 13.5, words: words)`: The size Arc's screenshot shows them at.

From `ImportFeature/SourceImport.swift`, which is gone. Its members are in `Features/Import/macOS/SourceImport.swift`.

- **`ImportSource.Browser.appToQuit`**: As Arc: the bundle identifier of the app that has to be quit before its import, if it has.
- **`ImportSourceProfile.label`**: As Arc's rows: a Chromium-family profile with its account, a Firefox one as "Profile (‹name›)".
- **`SourceImport`**: One profile of another browser on its way into an Ody profile, as Arc's `ImportProfile`.
- **`SourceImport.Status`**: As Arc's `ImportCategoriesStatus`.
- **`SourceImport.Result.failed`**: The categories still to come over.
- **`SourceImport.Result.unreadable`**: Those of them the importer was kept from: a file of Safari's by macOS, a Firefox profile by Firefox running. Ody's own: such history stays pending, so the first sheet's retry can bring it once the app has Full Disk Access or Firefox is quit.
- **`SourceImport.Result.folder`**: The engine's folder for this import, named after its source, and the source's root folders in it.
- **`SourceImport.Result.status`**: As Arc, which shows no error for what the importer was kept from: that alone is no failure.
- **`SourceImport.apply`**: As Arc: a new Profile gets a new Space, which `show` brings up at once, and an existing one gets its bookmarks in the Space the window shows. Ody's own, where Arc was not observed: if that Space is on another Profile, they go to the destination's first Space.
- **`SourceImport.name`**: The engine gives Firefox's only profile no name.
- **`SourceImport.Result.importing`**, at `if failed.contains(.bookmarks) { context.clearBookmarks() }`: As Arc: the engine's bookmark store is emptied before an import, and keeps it after.
- **`SourceImport.Result.retrying`**: Ody's own: a second go brings only what failed, since the engine would add history that came a second time.
- **`SourceImport.Result.importingPasswords`**: Ody's own: none for a Profile deleted in another window under the sheet, which the engine would make anew.
- **`SourceImport.Result.pin`**: As Arc: the ticked bookmarks in a pinned folder at the top of the Space, titled as the engine's folder. They get the icons the import brought. False when no Space of the destination is left to hold them: other windows stay usable under the picker.
- **`BrowserImport.Item.bookmarks`**: As the Arc import: a folder past the sidebar's depth gives way to what it holds. `depth` counts the pinned folder above it.
- **`BrowserImport.Item.pinned`**: Arc's rule for what a tick pins: a ticked row whole and at its own level, a source's root folder too, then what is ticked inside each unticked folder, lifted to that folder's level.

From `ImportFeature/SourceImportView.swift`, which is gone. Its members are in `Features/Import/macOS/SourceImportView.swift`, `Features/Import/macOS/ImportSourceStep.swift`, `Features/Import/macOS/ImportControls.swift`, `Features/Import/macOS/ImportBookmarkRows.swift`.

- **`ImportColor`**: Arc's import sheets as measured in dark appearance. The light values are Ody's own: Arc's light sheets weren't captured.
- **`ImportColor.quit`**: Arc's line asking to quit the browser, as captured: outside sRGB.
- **`ImportColor.listRule`**: The bookmark list is white in both appearances.
- **`ImportColor.diaTile`**: Arc's flat tile behind Dia's icon, where the other browsers get a tint of their own icon.
- **`ImportColor.firefoxTile`**: Arc's tile behind Firefox's icon, by its mean: Arc's is a shade lighter at the top than at the bottom.
- **`ImportColor.title`**: The passwords sheet's words, white in Arc's.
- **`ImportColor.dropTarget`**: Arc's `AuthFlow` colours for the passwords target, with the light and dark its asset catalogue gives.
- **`ImportColor.key`**: The target's key as captured in Arc's dark sheet: outside sRGB.
- **`ImportButton`**: Arc's import sheets show its dialog buttons without the key hints.
- **`ImportButton.hasKey`**: Return for the primary button and Escape for the other.
- **`ImportSourceStep`**: Arc's first import step: the browsers installed on this Mac, and under the chosen one its profiles, one of which is ticked. Arc itself is among them here.
- **`ImportSourceStep.isRunning`**: Whether the app to quit runs, nil until the workspace has said.
- **`ImportSourceStep.body`**, at `.task(id: appToQuit) {`: As Arc, which looks on this step only.
- **`ImportSourceStep.cardView`**, at `.scaleEffect(isOn ? 1.04 : 1)`: As Arc: the chosen card is drawn larger in its place, 182 pt wide for 175.
- **`ImportSourceStep.cardView`**, at `if isOn, profiles.count > 1 {`: As Arc: a browser with one profile lists none, and its card is the choice.
- **`SourceImportView`**: Arc's steps after the browser is chosen: the destination, the bookmark picker, and for Safari its passwords. Like Arc it shows no result when everything came over. Ody's own: what failed is named before the sheet closes or goes on to the passwords.
- **`SourceImportView.succeed`**: Closes the sheet as `dismiss` and shows Arc's toast.
- **`SourceImportView.hasChosen`**: Arc starts with no destination chosen.
- **`SourceImportView.end`**: As Arc: Safari's import goes on to its passwords, after the picker or with none, and the others end.
- **`SourceImportView.passwords`**: As Arc, the toast follows Done and Maybe Later. Ody's own: none when something didn't come or macOS kept it from the importer, and none after ✕. Arc's toast window flashed after an import that brought nothing too; its words then weren't read.
- **`SourceImportView.start`**, at `if !result.bookmarks.isEmpty || result.unreadable.contains(.bookmarks) {`: As Arc: bookmarks the importer was kept from get the picker too, with nothing in it.
- **`SourceImportView.all`**, at `if !all.isEmpty || source.browser != .firefox {`: As Arc: the row is there once an import ended, over nothing too. One that Firefox's lock stopped never ends there, and its list stays bare.
- **`BookmarkRows.endsList`**: As Arc's list: no rule under its last row.
- **`BookmarkRows.toggle`**: As Arc: a folder's box ticks the rows under it, and ticking them one by one leaves the folder's own box unticked. Ody's own, unseen in Arc: unticking a row unticks the folders above it, so what shows ticked is what gets pinned.
- **`BookmarkFolderRows`**: As seen in Arc, a folder of the first level is open. Ody's own: a folder's name opens and closes it, where Arc's picker ends at the second level, with a folder there as one closed row.
- **`BookmarkRow.isOpen`**: Nil for a bookmark.
- **`BookmarkRow.body`**, at `.padding(.top, 4).padding(.bottom, 16).frame(minHeight: 40).contentShape(Rectangle())`: As Arc's rows: what a row holds sits 6 pt above its middle.
- **`NSImage.averageColor`**: The icon's mean colour, for the tile Arc tints behind a browser's icon.

From `WorkspaceClient/WorkspaceClient.swift`, now `Features/Import/macOS/WorkspaceClient.swift`.

- **`WorkspaceClient`**: Arc's `WorkspaceClient`, cut to what the import needs.
- **`WorkspaceClient.isApplicationRunning`**: Arc's `isApplicationRunningPublisher`: whether an app with this bundle identifier runs, now and each time the answer may have changed.

Return to the [feature inventory](../README.md).
