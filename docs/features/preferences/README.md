# Settings window

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

The settings window has Arc's five panes. Each pane takes the owners it
edits: the profile queries, the Space records, the shortcut client, the ad
blocker, the link routes and the Peek link preferences.

## Where it lives

- `PreferencesFeature/` holds the window and its panes.
- `SettingsClients` lists what the window needs from the application.
  `ApplicationScope` fills it, in `Features/Application/macOS/ApplicationScope+Profiles.swift`.
- `Features/Settings/SearchChoices.swift` holds the search engine choices a
  profile offers.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Files outside the feature folders

`PreferencesFeature/AirTrafficControlSheet.swift` keeps these members.

- **`AirTrafficControlSheet`**: As Arc's `LinkRoutingEditor`: edits a copy of the routes, and ✕ or Escape hands it to the client with blank routes dropped. Arc shows one URL per route, though a route can hold several.
- **`AirTrafficControlSheet.body`**, at `if routing.rules.isEmpty {`: Arc's empty state wasn't seen; its dialog holds this text, so it is shown here with no routes.
- **`AirTrafficControlSheet.destination`**: As Arc's: every Space in sidebar order as "Space (Profile)", then Most Recent Space and Little Arc.
- **`AirTrafficControlSheet.little`**, at `Text("Little Ody").tag(little)`: As seen in Arc: no further choice, stored on the most recent Space.
- **`AirTrafficControlSheet.title`**: Blank for a Space that is gone, as Arc's.

`PreferencesFeature/GeneralPreferencePane.swift` keeps these members.

- **`GeneralPreferencePane.body`**, at `.popover(isPresented: $showsUpdateInfo) {`: Ody's own words, where Arc's button opens its help article.
- **`GeneralPreferencePane.body`**, at `Toggle(`: Ody's own: off and dimmed in a build that has no updater.
- **`QuitWarning`**: Arc's key. On by default is LIKELY Arc's: it stores only changed settings, and an install was seen holding this one off beside the auto-update setting, which ships on.

`PreferencesFeature/LinksPreferencePane.swift` keeps these members.

- **`LinksPreferencePane.littleShortcut`**: As Arc's row, which names the shortcut New Little Arc Window has now.

`PreferencesFeature/ProfilePreferencePane.swift` keeps these members.

- **`ProfilePreferencePane`**: Arc's Profiles pane at Arc's measures: the profiles on the left, the chosen one's settings on the right, with one profile too.
- **`DataActionButtonsView`**: Arc's "Your Data and Settings": each row opens one of Chromium's pages for the profile. Clear Browsing Data opens the privacy page, as Arc's does.
- **`EditProfilesFooterView`**: Arc's strip under the profile list. Its glyphs have no hover look and lighten while pressed.
- **`EditProfilesFooterView.body`**, at `.accessibilityHint(`: As Arc's: on a disabled button the text is never drawn and reaches only accessibility.
- **`View.preferencePopup`**: Arc's popups: 136 to 155 wide by their title, centred in a column of 180 at the row's right edge.

`PreferencesFeature/SearchSettingsSection.swift` keeps these members.

- **`SearchSettingsSection`**: Arc's search settings for a profile: the default engine, Search Settings… for Chromium's page, and whether the engine suggests as you type. They wait for the profile's engines to load.
- **`SearchSettingsSection.defaultChoices`**: As Arc's popup: Chromium's prepopulated engines, and the default when it is another.

`PreferencesFeature/SettingsWindow.swift` keeps these members.

- **`SettingsWindowController`**: As Arc's Settings: toolbar tabs, one fixed size for every pane, and the title is the pane's name.
- **`SettingsWindowController.showWindow`**: Arc's opens on its first pane and on the default profile each time; Ody's first pane is General.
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

`PreferencesFeature/ShortcutsPane+Descriptions.swift` keeps these members.

- **`ShortcutsPane.rowOrder`**: As Arc's rows, by name, then by ID where Arc's order of two same-named rows isn't stable.
- **`ShortcutsPane.rowNames`**: As Arc's row names, by ID: a Space's binding reads as going to it, and a row named as the one before it is an alternate.
- **`ShortcutsPane.description`**: Arc's sentences for the actions Ody has, with its words for one without.

`SharedAppFeature/RestoreWindowsPreference.swift` keeps these members.

- **`RestoreWindowsPreference`**: Arc's "When opening Arc, restore windows from previous session". AppKit brings the windows back whatever it says; the switch decides whether the last session's pages come with them.
- **`RestoreWindowsPreference.key`**: Arc's key, on when absent, as Arc registers it.
- **`RestoreWindowsPreference.registerAtLaunch`**: As Arc's launch: the first time, the key takes the system's "Close windows when quitting an application". AppKit is then told to keep the windows always, and the key carries the choice.
- **`RestoreWindowsPreference.restoresLastSession`**: As Arc's engine flag, set at launch: never with `ApplePersistenceIgnoreState`, and always on the relaunch after an automatic update.

Return to the [feature inventory](../README.md).
