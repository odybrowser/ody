# Settings window

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

The settings window has Arc's five panes. Each pane takes the owners it
edits: the profile queries, the Space records, the shortcut client, the ad
blocker, the sites Memory Saver keeps active, the link routes and the Peek
link preferences.

## Where it lives

- `Features/Settings/macOS/` holds the window and its panes.
- `SettingsClients` lists what the window needs from the application.
  `ApplicationScope` fills it, in `Features/Application/macOS/ApplicationScope+Profiles.swift`.
- `Features/Settings/SearchChoices.swift` holds the search engine choices a
  profile offers.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Settings views and native code

`Features/Settings/macOS/AirTrafficControlSheet.swift` keeps these members.

- **`AirTrafficControlSheet`**: As Arc's `LinkRoutingEditor`: edits a copy of the routes, and ✕ or Escape hands it to the client with blank routes dropped. Arc shows one URL per route, though a route can hold several.
- **`AirTrafficControlSheet.body`**, at `if routing.rules.isEmpty {`: Arc's empty state wasn't seen; its dialog holds this text, so it is shown here with no routes.
- **`AirTrafficControlSheet.destination`**: As Arc's: every Space in sidebar order as "Space (Profile)", then Most Recent Space and Little Arc.
- **`AirTrafficControlSheet.little`**, at `Text("Little Ody").tag(little)`: As seen in Arc: no further choice, stored on the most recent Space.
- **`AirTrafficControlSheet.title`**: Blank for a Space that is gone, as Arc's.

`Features/Settings/macOS/GeneralPreferencePane.swift` keeps these members.

- **`GeneralPreferencePane.body`**, at `.popover(isPresented: $showsUpdateInfo) {`: Ody's own words, where Arc's button opens its help article.
- **`GeneralPreferencePane.body`**, at `Toggle(`: Ody's own: off and dimmed in a build that has no updater.
- **`QuitWarning`**: Arc's key. On by default is LIKELY Arc's: it stores only changed settings, and an install was seen holding this one off beside the auto-update setting, which ships on.

`Features/Settings/macOS/AdBlockPreferences.swift` draws General's ad blocker
section and `AdBlockSettingsDialog.swift` its Advanced Ad Block Settings
dialog. The [ad blocker](../ad-blocker/README.md) note says which of their
words and sizes are Arc's.

`Features/Settings/macOS/MemorySaverPreferences.swift` draws Advanced's
Performance section: the Memory Saver switch and a profile's list of sites
kept active. The [page lifecycle](../page-lifecycle/README.md#memory-saver)
note has its rules and its members' decisions. The section, its words and
its layout are Ody's own.

`Features/Settings/macOS/AnalyticsPreferences.swift` draws General's Usage
Data section: one control, its explanation, a line in red with Try Again
when a choice [could not be saved](../usage-data/README.md#when-a-choice-cannot-be-saved)
and a link to the [usage data](../usage-data/README.md) page. It is Ody's
own. The ad blocker
and Memory Saver sections take a `used` closure and call it when one of
their controls changes, which is what that page counts for them.

`Features/Settings/macOS/LinksPreferencePane.swift` keeps these members.

- **`LinksPreferencePane.littleShortcut`**: As Arc's row, which names the shortcut New Little Arc Window has now.

From `PreferencesFeature/ProfilePreferencePane.swift`, split into `Features/Settings/macOS/ProfilePreferencePane.swift`, `Features/Settings/macOS/ProfileList.swift`, `Features/Settings/macOS/PreferencesPaneSection.swift`.

- **`ProfilePreferencePane`**: Arc's Profiles pane at Arc's measures: the profiles on the left, the chosen one's settings on the right, with one profile too.
- **`DataActionButtonsView`**: Arc's "Your Data and Settings": each row opens one of Chromium's pages for the profile. Clear Browsing Data opens the privacy page, as Arc's does.
- **`EditProfilesFooterView`**: Arc's strip under the profile list. Its glyphs have no hover look and lighten while pressed.
- **`EditProfilesFooterView.body`**, at `.accessibilityHint(`: As Arc's: on a disabled button the text is never drawn and reaches only accessibility.
- **`View.preferencePopup`**: Arc's popups: 136 to 155 wide by their title, centred in a column of 180 at the row's right edge.

`Features/Settings/macOS/SearchSettingsSection.swift` keeps these members.

- **`SearchSettingsSection`**: Arc's search settings for a profile: the default engine, Search Settings… for Chromium's page, and whether the engine suggests as you type. They wait for the profile's engines to load.
- **`SearchSettingsSection.defaultChoices`**: As Arc's popup: Chromium's prepopulated engines, and the default when it is another.

From `PreferencesFeature/SettingsWindow.swift`, split into `Features/Settings/macOS/SettingsWindow.swift`, `Features/Settings/macOS/PreferencesState.swift`.

- **`SettingsWindowController`**: As Arc's Settings: toolbar tabs, one fixed size for every pane, and the title is the pane's name.
- **`SettingsWindowController.showWindow`**: Arc's opens on its first pane and on the default profile each time; Ody's first pane is General.
- **`SettingsWindowController.showWindow`**, at `makeFirstResponder(nil)`, and **`SettingsTabs.tabView(_:didSelect:)`**: Ody's own. AppKit gives the keyboard to the Memory Saver site field, its pane's only text field, when that pane becomes the selected one, and did so when the window opened while the field was in General. Both clear it afterwards, and bringing an already open window forward keeps the current edit. The field is in Advanced since 2026-12-31, so `SettingsTabs` clears for Advanced. `showWindow` still clears on opening. Setting each tab's `initialFirstResponder` instead was tried: the next key view then no longer reached the field, and returning to General still focused it.
- **`SettingsWindow.sendEvent`**: Ody's own. In Advanced, where the site field is, a click outside the field being edited ends the edit and keeps what was typed. The click still reaches its target, so Add Site works on the first click. A hosted field's `visibleRect` spans the whole pane, so it is intersected with the bounds. Escape is the field's own, in the [page lifecycle](../page-lifecycle/README.md#site-field-focus) note with the run.
- **`SettingsWindowController.showShortcuts`**: As Arc's `showPreferences(pane:initiallySelectedKeyBindableActionIdentifier:)`: the Shortcuts pane with the binding on its detail side, and the list left where it is.
- **`SettingsWindowController.bringForwardIfOpen`**: As Arc: an open Settings comes back in front, key, once a create sheet ends with no question about Spaces after it, wherever the sheet was opened from. Arc makes no call for it; making one is Ody's own.
- **`SettingsWindowController.profileCreated`**: As Arc: the list is read again and shows the new profile.
- **`SettingsWindowController.delete`**: As Arc: a sheet on Settings; then the pane shows the profile of the frontmost browser window's Space.
- **`SettingsWindowController.delete`**, at `guard !store.importHistory.running.contains(profile.id) else {`: Ody's own: the sheet stays and says why while the engine imports history into the profile.
- **`SettingsWindowController.askAboutArchive`**: Arc's question once profiles archive at different intervals: the profile's own value is already written.
- **`SettingsWindowController.rename`**: As Arc: a sheet on Settings, and the engine takes the name with no word back.
- **`ProfileState`**: As Arc's `ProfilePreferences.State`: a profile as the pane lists it.
- **`PreferencesState`**: As Arc's `PreferencesFeature.State`: the profile the Profiles pane shows, and the engine's profiles in its order, read when Settings opens and after a profile is made, renamed or deleted.
- **`PreferencesState.selectedKeyBindableActionIdentifier`**: Arc's `initiallySelectedKeyBindableActionIdentifier`, and the Shortcuts pane's selection after.
- **`PreferencesState.showsAirTrafficControl`**: Arc's `isLinkRoutingPresented` when Air Traffic Control is opened from the command bar.

From `PreferencesFeature/ShortcutsPane+Descriptions.swift`, now `Features/Settings/macOS/ShortcutDescriptions.swift`.

- **`ShortcutDescriptions.rowOrder`**: As Arc's rows, by name, then by ID where Arc's order of two same-named rows isn't stable.
- **`ShortcutDescriptions.rowNames`**: As Arc's row names, by ID: a Space's binding reads as going to it, and a row named as the one before it is an alternate.
- **`ShortcutDescriptions.description`**: Arc's sentences for the actions Ody has, with its words for one without.

From `SiteSearchMigrations.swift`, split into `Features/Settings/macOS/SiteSearchMigrations.swift`, `Features/Settings/SiteSearchSeed.swift`.

- **`SiteSearchMigrations`**: As Arc's `SiteSearchMigrations`: its popular site searches go to every profile once per installation, and to each profile made after.
- **`SiteSearchSeed.once`**: The stub lists only the profiles made through it, so the flag waits for an engine that lists them all.

From `PreferencesFeature/ShortcutsPane.swift`, split into `Features/Settings/macOS/ShortcutsPane.swift`, `Features/Settings/macOS/ShortcutsList.swift`, `Features/Settings/macOS/ShortcutRow.swift`, `Features/Settings/macOS/ShortcutDetail.swift`, `Features/Settings/macOS/ShortcutDetailButtonStyle.swift`, `Features/Settings/macOS/ShortcutKeyCaps.swift`, `Features/Settings/macOS/LargeKeyCaps.swift`, `Features/Settings/macOS/ShortcutConflictCard.swift`, `Features/Commands/macOS/KeyBindings/KeyBinding+Matching.swift`.

- **`ShortcutsList.section`**: As measured in Arc: the title under the search field sits between two lines, a later one has none and stands closer to its rows.
- **`ShortcutConflictCard`**: Arc's card over a conflict's badge, which comes with the pointer.
- **`ShortcutDetailButtonStyle`**: Arc's buttons under the detail side: 24 pt tall and grey.
- **`ShortcutKeyCaps`**: A row's key caps, "---" for none, with the recorder over them: grey at rest, a pale border under the pointer, blue with a pale ring while the recorder has the keyboard.
- **`LargeKeyCaps`**: The detail side's caps: one a symbol in a 201 pt row, 65 pt each until four have to fit, and two blank faded ones for no shortcut. Blue, and red for a shortcut in conflict.
- **`LargeKeyCaps.smile`**: Stands for the face Arc draws on the second cap while nothing is selected.
- **`Collection.matching`**: As Arc's `bindings(matching:)`: a row matches by its name, or by its shortcut when the text reads as one, in words, in symbols or joined by "+" or "-". Modifiers the text doesn't name may be on the shortcut too.
- **`Collection.parseShortcut`**, at `tokens = tokens.flatMap { token -> [String] in`: "⌘e" is its symbols and then the key.

From `PreferencesFeature/AdvancedPreferencePane.swift`, now `Features/Settings/macOS/AdvancedPreferencePane.swift`.

- **`AdvancedPreferencePane`**: As Arc's Advanced pane, with only the rows whose feature Ody has, each in Arc's section and order. Ody's own: the [Memory Saver](../page-lifecycle/README.md#memory-saver) section above More Settings…, moved from General on 2026-12-31. The pane reads the profiles from `PreferencesState` in `body`, so the section's picker follows a profile made, renamed or deleted while Settings is open.
- **`AdvancedPreferencePane.setRestoresLastSession`**: As Arc's switch, which also sets the engine's feature as it changes.
- **`AdvancedPreferencePane.inverted`**: Arc stores these switches as `…Disabled`, written false when turned on.

From `PreferencesFeature/AutoArchiveView.swift`, now `Features/Settings/macOS/AutoArchiveView.swift`.

- **`AutoArchiveProfilesDialog`**: Arc's prompt after an interval change, with Arc's wording under Ody's name. Escape keeps it to the one profile.

From `PreferencesFeature/DownloadLocationView.swift`, now `Features/Settings/macOS/DownloadLocationView.swift`.

- **`DownloadLocationView`**: Arc's "Download location": the folder, Other… to choose one, and Ask every time, which has the engine show its Save panel for each download. It reads the profile's preferences as the engine reports them, so it waits for the profile to load and follows a change made on Chrome's settings page.
- **`DownloadLocationView.chooseFolder`**: After the menu has closed: a panel run from inside its action never becomes key.

From `PreferencesFeature/EssentialShortcutsCallout.swift`, now `Features/Settings/macOS/EssentialShortcutsCallout.swift`.

- **`EssentialShortcutsCallout.actions`**: Ody's guide uses the user's current menu bindings so it also teaches customized shortcuts.

From `PreferencesFeature/KeyboardShortcutInputView.swift`, now `Features/Settings/macOS/KeyboardShortcutInputView.swift`.

- **`KeyboardShortcutInputView`**: Arc's `KeyboardShortcutInputView`, the recorder under a row's key caps. A click makes it first responder, and while it is, a local monitor takes the keys.
- **`KeyboardShortcutInputView.onBindingUpdated`**: The modifiers held so far.
- **`KeyboardShortcutInputView.onBindingCommitted`**: Nil unsets the action.
- **`KeyboardShortcutInputView.handle`**: As Arc's monitor. A shortcut needs Control, Option or Command, or a function key. A plain key otherwise beeps and recording goes on; a shortcut a user may not set beeps and ends it. Tab and Escape end it with nothing changed, and Delete unsets.

From `PreferencesFeature/NameChangeDialog.swift`, now `Features/Settings/macOS/NameChangeDialog.swift`.

- **`NameChangeDialog`**: Arc's `NameChangeDialog` for a profile. As Arc's: the name isn't cut, a name over 256 characters or another profile's keeps Save off with a message, and a reserved name gets the duplicate's message.
- **`NameChangeDialog.enteredNameInvalid`**: Arc skips both checks when there is no other profile.

### Session rules

`Features/Sessions/RestoreWindowsPreference.swift` keeps these members.

- **`RestoreWindowsPreference`**: Arc's "When opening Arc, restore windows from previous session". AppKit brings the windows back whatever it says; the switch decides whether the last session's pages come with them.
- **`RestoreWindowsPreference.key`**: Arc's key, on when absent, as Arc registers it.
- **`RestoreWindowsPreference.registerAtLaunch`**: As Arc's launch: the first time, the key takes the system's "Close windows when quitting an application". AppKit is then told to keep the windows always, and the key carries the choice.
- **`RestoreWindowsPreference.restoresLastSession`**: As Arc's engine flag, set at launch: never with `ApplePersistenceIgnoreState`, and always on the relaunch after an automatic update.

Return to the [feature inventory](../README.md).
