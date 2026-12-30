# App shell decisions

Ody implementation notes. `ApplicationDelegate` opens and restores windows,
routes links from other apps and starts the quit. `BrowserWindowController` is
one window's AppKit side. `SidebarStore` held the sidebar state, the open
windows and their saves, and `SessionRestorationClient` kept the engine tab
each sidebar item had. Brief 41 retired those two:
[`ApplicationScope`](../store-shell/README.md) holds the stores and the open
windows, and a content's session link is saved with it by the
[storage](../storage/README.md#matching-restored-pages). Their entries below
keep the names they had.

Since briefs 09–13 these four hand the pages, a window's close and the quit to
the [window runtime](../window-runtime/README.md) and its quit coordinator, and
their sources carry no comments. The decisions, Arc observations and
workarounds that stood beside their members are kept here, by member name, in
source order. They were moved out of the files named in each heading on
December 25, 2026 with their wording unchanged. "As Arc's" names the Arc type
or member a decision mirrors, "as seen in Arc" a live observation, and "Ody's
own" a choice made where Arc's behavior is unknown. An entry with "at" belongs
to the statement quoted after it inside that member.

When a member moves into a feature controller, move its entry to that
feature's notes and delete it here.

## Application delegate

`ui/Sources/Ody/Features/Application/macOS/ApplicationDelegate.swift`, where it moved

- **`incognitoDisabled`**: As ADK's `incognitoDisabled`: the app's `IncognitoModeAvailability` default is 1, as read at launch.
- **`pendingRestorations`**: The windows AppKit asked back before the app was ready for them.
- **`restoresWindowsThroughAppKitKey`**: Ody's own: the first launch with AppKit's restoration has no saved state yet, so `windows.json`'s windows open once the way they did before.
- **`restoreWindow`**: As Arc's `AppDelegate`: AppKit hands back each window it kept, and the window comes back from its record in `windows.json` once the app is ready. A window with no record isn't restored.
- **`restoreWindow`**, at `guard !state.decodeBool(forKey: BrowserWindowController.isLittleArcKey)…`: As Arc's: a Little window comes back only on the relaunch after an automatic update.
- **`initialAnimation`**: As Arc's: a window that comes back shimmers, unless it was minimised or full screen or its state doesn't say.
- **`finishLaunching`**, at `Task { [weak self, engine] in`: As Arc's `SharedAppFeature` on a browser the engine made, for a Little window's page or an extension's window: a Little window on its profile claims it, and its page comes with it. Ody's own: an incognito one, as an extension's, goes to a new incognito window, where Arc's Little window claims no browser and its page runs unseen.
- **`finishLaunching`**, at `if !spaceNamesWithMissingProfiles.isEmpty {`: From the run loop, so the pages go on working under the alert: they run on the main queue.
- **`warnAboutMissingProfiles`**: With Arc's second's wait after the windows are back.
- **`openExternalLinks`**: As seen in Arc: in the last key window, switched to the routed Space, Most Recent being the one it shows; with none open, in a new one with no command bar. A link routed to Little Arc, or with no route while its switch is on, opens in a Little window, on the profile its host was last switched to there.
- **`openExternalLinks`**, at `let front = frontWindows.first { $0.sidebarContext == .global } ?? openW…`: As seen in Arc: never a Blank or incognito window, even a key one.
- **`application(_:continue:restorationHandler:)`**: As Dia's, read statically in Dia 1.63.0: a page handed off from an iPhone or iPad arrives as an activity, and its `webpageURL` goes the way of a link from another app, kept until the launch is over as one is; an activity with no address is turned away. Arc's was not read. Ody's own: only `NSUserActivityTypeBrowsingWeb` is taken, and its address passes the test a link from another app does, http or https with a host. The live bundle names that type under `NSUserActivityTypes`, which it has from Chromium's `Info.plist`; the stub's names none and gets no Handoff from a device.
- **`application(_:continue:restorationHandler:)`**, at `openExternal([url])`: AppKit hands over the activity a launch came with after `applicationDidFinishLaunching`, as seen with a bare AppKit app on macOS 27, so the wait for the launch is there for an activity that comes sooner. Checked on the stub and the live engine with activities LaunchServices delivered from a tool on the same Mac, and with direct calls for the wait and the answers; never from an iPhone, and never with every window closed.
- **`applicationShouldHandleReopen`**: As Arc's `handleReopen`: with no window open, a new one with nothing selected and the command bar open.
- **`applicationDockMenu`**: As Arc's, whose two Little rows wait on a flag it turns on remotely.
- **`autoUpdateRequiredIdleDuration`**: Arc's `auto-update-required-idle-duration-in-seconds`, a remote value, as an install held it in December 2026.
- **`inactiveLengthSatisfiedForAutoUpdate`**: As Arc's `AppState+AutoUpdate`: the app restarts into the staged update unless something would be interrupted, and otherwise says nothing and waits for the next time away. The reasons carry the names of Arc's `auto_update_flow_aborted`. Arc also holds back for a page with a form being filled in, which it has turned off remotely and Ody leaves out. Running downloads are Ody's own reason: what Arc's quit asks during this restart is unknown, and Ody's would ask about them with nobody there. A page that asks to stay still does; answered Stay, the restart is turned away and tried again after the next time away, as Arc's.
- **`inactiveLengthSatisfiedForAutoUpdate`**, at `RunLoop.main.perform { [softwareUpdate] in`: Arc retries a restart that was turned away through its own `retryUpdateTermination`, not read further. From the run loop, as any quit that may wait on a page: never inside this task.
- **`blankWindow`**: As Arc's `onCreateNewBlankWindow`: a window on a sidebar of its own, one Space on the last focused profile; the command bar opens, as for any new window.
- **`createNewWindow`**: Ody's own: the app comes forward, which the Dock doesn't do for a row of its menu.
- **`showAllLittleWindows`**: As Arc's `onShowAllLittleArcWindows`: on the main screen.
- **`closeAllLittleWindows`**: Ody's own: as by each one's close button. What Arc's `onCloseAllLittleArcWindows` does to a window is unknown.
- **`newLittleBrowserWindow`**: Arc's `newLittleBrowserWindow:`.
- **`createOrFocusLittleWindow`**: As Arc's `createOrFocusLittleBrowserWindow`. A link goes to the Little window that was opened on that very address, as a new page in front; anything else makes a window, on the profile given or, as Arc's `lastUsedProfileFromStandardWindow`, the one of the last key window that is neither incognito nor Little, else the engine's first. A link's window and a created browser's open on its page, the others on the command bar alone.
- **`createOrFocusLittleWindow`**, at `open.little?.session = session`: As Arc's `updateSession`: the window takes the new session, and its tip is looked at again.
- **`littleDestination`**: As Arc's: the Space the front-most standard window of the profile shows, else the profile's first.
- **`lastFocusedProfileID`**: As Arc's `WindowsData.lastFocusedProfile`: the Space's profile of the frontmost window that isn't incognito, else the default one.
- **`newIncognitoWindow`**: As Arc's `newIncognitoWindow:`: a window on the incognito context of the last focused profile, as Arc's `createWindow` takes it for the incognito style, with its own sidebar kept in memory; the command bar opens, as for any new window.
- **`openLinkInIncognitoWindow`**: As Arc's `onOpenLinkInIncognitoWindow`: a new tab at the top of the newest incognito window, whatever its profile, which comes forward, else of a new one with no command bar.
- **`openURLInNewWindow`**: As Arc's `createTabInNewWindow(url:isIncognito:)`, as seen in Arc: an incognito window's link opens a new incognito window; a global window's, from inside a Peek, a global one on its Space; and a Blank Window's a global one on the last key global window's Space. At the top of its tabs, selected, with no command bar, cascaded from the source. With no global window open, the first Space is Ody's own.
- **`showAbout`**: AppKit's About panel with the engine's line under the version, as Arc's window words it, and no copyright.
- **`showPreferences`**: Arc's name for it, by which macOS 26 gives the menu item its gear.
- **`setAsDefaultBrowser`**: As Arc's: http, then https. macOS asks before it changes either.
- **`checkForUpdates`**: As Arc's reducer: an update that is ready asks to restart, in Arc's words. Arc draws its own panel over the key window; a sheet there is Ody's, as for its quit warning.
- **`validateMenuItem`**, at `return !(NSApplication.shared.keyWindow?.windowController is SettingsWin…`: As Arc: not while Settings is key.
- **`validateMenuItem`**, at `guard !(NSApplication.shared.keyWindow?.windowController is SettingsWind…`: As Arc: not while Settings is key, and incognito not while it is disabled.
- **`validateMenuItem`**, at `let controller = NSApplication.shared.keyWindow?.windowController as? Br…`: As seen in Arc: not while the window shows a split, which has no window toolbar.
- **`quit`**: As Arc: ⌘Q and Quit ask first while the warning is on, before any page is asked; quitting from the Dock or at logout doesn't.
- **`quit`**, at `if let key = windows.first(where: { $0.window?.isKeyWindow == true }), k…`: As Arc's `userQuitApp:`: a key Little window that is its bar alone closes first.
- **`terminateFromRunLoop`**: Quitting waits on pages' prompts, which run on the main queue, so it starts from the run loop: never inside the engine's task that delivered ⌘Q from a focused page, nor under a sheet that is still closing.
- **`importBrowserData`**, at `var relaunches = false`: AppKit doesn't quit under a sheet, so the import's restart closes it first.
- **`openHelp`**: As Arc's help links in Settings: a new tab in the frontmost global window's Space, which comes forward while Settings stays open; as seen in Arc, a window with a sidebar of its own is passed over. A new window when none is open is Ody's own.
- **`openSettings`**: As Arc: Settings closes, except for Advanced's More Settings…, then the page opens as a new tab at the top of a Space of the profile, in a window showing one, else in the frontmost window, which moves to one, and never a window with a sidebar of its own, as Arc's `openURLInStandardWindow` picks. A profile without a Space gets no page. Which of its Spaces, and a new window when none is open, are Ody's own.
- **`createProfile`**: As Arc's + in Settings: the create sheet goes on the last key browser window, which comes forward, a Blank or incognito one too, as seen in Arc. With no browser window there is none.
- **`globalWindow`**: As Arc's `moveItemsToGlobalDestination`, in the windows' front-to-back order: the first global window on the Space, else the first global one, else a new one on the Space with nothing selected and no command bar.
- **`frontLittleWindows`**: Front to back, by window number: `orderedWindows` has no panels, which Little windows are.
- **`relaunch`**: Quits and opens the bundle again once this process is gone, with the data directory it was given, as Arc does after a restore.
- **`openWindow`**: A new window opens on the key window's Space, or on the one asked for, else on the last focused one, as Arc's. A restored one brings its own selection. One opened for a tab of `source` opens beside it on its Space and selects the tab, as Arc's Open Link in New Window does. A window with a sidebar of its own opens on its container's Space, made here unless a restored record finds it; one whose container is gone comes back global.
- **`openWindow`**, at `let previous = (windows.first { $0.model === source } ?? key)?.window`: As seen in Arc: from the key window.
- **`MissingProfileAlert`**: Arc's alert, with its words.

## Browser window controller

`ui/Sources/Ody/Features/Windows/macOS/BrowserWindowController.swift`, where it moved

- **`frameName`**: Arc's name, less the `Optional(…)` its key has around the bundle ID: the frame the last window closed at, which a window opened with none open cascades from.
- **`layout`**: None in a Little window, which has no sidebar to lay out.
- **`windowButtons`**: As Arc's `BrowserWindow.windowButtons`: the title bar's own, taken before the sidebar's header makes its set, which the window would hand out in their place. They show only in full screen.
- **`init`**, at `if let record { model.restore(record) }`: As Arc's: a window that comes back is on its Space from its first frame, so before the layout reads it.
- **`init`**, at `window.identifier = NSUserInterfaceItemIdentifier(id.uuidString)`: As Arc's browser windows: AppKit keeps them across a quit and hands them back by the window's ID.
- **`init`**, at `window.isRestorable = model.sidebarContext != .incognito`: As Arc's: an incognito window is never handed back. A Little one is, and is refused there.
- **`open`**, at `var presentation: (source: NSPoint, frame: NSRect)?`: As Arc's: a link's window opens covering its screen, its card growing out of the pointer, and takes its frame once the card has settled. One from the menu or the hot key is at its frame at once.
- **`open`**, at `window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: from.…`: As seen in Arc: a step on from the saved frame too.
- **`open`**, at `if case .shimmer = initialAnimation { DispatchQueue.main.async { window.…`: As Arc's `WindowViewController`: from the run loop, when the window has the frame it came back with.
- **`open`**, at `viewTimer = Task { [weak self] in`: As Arc's per-window timer: each minute the shown tab counts as viewed, unless the window is fully hidden.
- **`observeLittlePresentation`**: As seen in Arc: the bar's window becomes the page's in one step, about the bar's centre, and takes its smallest size from then on.
- **`dismissLittleWindow`**: As Arc's close: the window floats if it is key, and a link's puts its card back towards the point it came from; one from the menu or the hot key just goes.
- **`saveLittleFrame`**: As Arc's Peek layout controller: the frame is kept when a page window is moved or its resize ends.
- **`isLittleArcKey`**: Arc's `WindowConstants.isLittleArc`, which its restore reads to refuse a Little window.
- **`isMiniaturizedKey`**: Arc's `WindowConstants.isMiniaturized` and `isFullscreen`, which its restore reads to pick a window's entrance.
- **`observeModalItemSwitcher`**: As Arc's `WindowViewController`: the switcher's window controller lives as long as the window's switcher.
- **`observeTitle`**, at `window.title = title.isEmpty ? "Little Ody" : title`: As Arc's: the Window menu item alone has the prefix.
- **`windowDidEnterFullScreen`**: AppKit doesn't encode the window's state again once it is full screen or back out of it.
- **`windowDidBecomeKey`**, at `let devTools = model.page?.devTools.view`: As Arc's: DevTools that had the keyboard keep it.
- **`windowDidBecomeKey`**, at `let field = ((window?.firstResponder as? NSText)?.delegate as AnyObject?…`: As Arc's: the find bar's field keeps the keyboard. Ody's own: so does an inline sidebar rename.
- **`windowDidResignKey`**: As Arc's: a Little window that is still its bar alone closes when it stops being key, whatever took the key.
- **`windowShouldClose`**: As Arc's `beginClose`, whose gate tests neither the window's kind nor how many there are: the pages that can go to another window go first, then the window asks those it still holds.
- **`exit`**: As Arc's `MainMenuAction.exit` over a Peek: it closes, asked for a second Escape or not.
- **`canExit`**: Ody's own, as Arc's validation wasn't read: only where the key is the Peek's to take, so a field that is editing, the command bar and a page in full screen keep their Escape. With a field of the Peek's page active the key is left to the page's own report of it, which asks for a second one.
- **`expandPeek`**: Arc's `openInCurrentSpace:`, which a Little window answers too.
- **`closeFocusedSplitViewPanel`**: As seen in Arc: the same as closing the focused pane's tab.
- **`revealCurrentTabInSidebar`**: As seen in Arc: the row scrolls into view where the sidebar shows, and a hidden sidebar stays away.
- **`rename`**: As seen in Arc: the row's own field, in a hidden sidebar brought out for it.
- **`newFolder`**: As Arc's Tabs ▸ New Folder… (`0x102bb03c0`): modal sheet with Create disabled while empty.
- **`newProfile`**: As Arc's File ▸ New Profile: the create sheet with the window's Space ticked.
- **`toggleSidebarMode`**: Not `toggleSidebar:`, which AppKit's own responders answer first, as Arc's `toggleArcSidebar:` isn't.
- **`toggleSidebarMode`**, at `if model.library == .spaces { model.exitLibrary() }`: Ody's own: Spaces takes over the sidebar's spot, so dismiss it to reveal the result of the toggle.
- **`share`**: As seen in Arc: the system's share menu for the page, hanging from the middle of the window's top edge.
- **`toggleStayOnTop`**: As seen in Arc: this window alone floats over the others, and its row is ticked.
- **`performFindCommand`**: Arc's one action for the Find items, each carrying its `FindCommand`; Find and Replace and Jump to Selection carry none and do nothing, as in Arc. It is its own action, apart from `performWindowCommand`, so the find bar's field can answer it first.
- **`firstResponderEditsText`**: Arc's `canConsumeArrowEvents`, negated: the first responder is in AppKit text that can be edited.
- **`closeTab`**: The Peek when one is shown, else the multi-selection, else the selected tab, else the window.
- **`closeTab`**, at `let splitID = model.selectedTabID.flatMap {`: As seen in Arc: the rows go whatever is shown; a Favorite stays, and a split goes whole with them. Ody's own: a pinned split is unloaded, as by ⌘W alone.
- **`closeTab`**, at `if let splitID { pinned ? model.closeSplitViewPages(splitID) : model.clo…`: The split first: a loaded row's close finishes later, and the split's would pick it to show.
- **`closeTab`**, at `model.closeSplitViewPages(splitID)`: As seen in Arc: ⌘W on a pinned split's pane unloads the whole split.
- **`validateMenuItem`**: The window's commands wait while a dialog is up, as Arc swallows them; other windows and quit stay usable.
- **`validateMenuItem`**, at `item.title = "Open in \(model.littleDestinationSpace?.name ?? "")"`: As seen in Arc: the Tabs menu names the Space the button does.
- **`validateMenuItem`**, at `item.title = model.peek != nil ? "Open in \(model.space?.name ?? "")" : …`: As seen in Arc: the shown Space's name, wherever Air Traffic Control sends it, and no item without a Peek.
- **`validateMenuItem`**, at `if item.action == #selector(closeTab(_:)) {`: Arc takes Archive Tab out of the menu while a download's preview shows.
- **`validateMenuItem`**, at `if item.action == #selector(clearCacheAndRefresh(_:)) || item.action == …`: As Arc: gone from the menu, not greyed, while the window shows no page.
- **`validateMenuItem`**, at `let arrows = ["goBack_Alternate", "goForward_Alternate"]`: Ody's own, as Arc's isn't traced: ⌘← and ⌘→ stay with a text field that is editing.
- **`validateMenuItem`**, at `let editsSpace = [`: As Arc: the Create a Space panel holds back creating and editing a Space, not moving between them.
- **`validateMenuItem`**, at `if model.sidebarContext != .global, let action = item.action {`: As seen in Arc: a window with a sidebar of its own has no Spaces to edit or move between and no pins, and no Change Profile or New Profile at all. Favorite Tab, which Arc has in no menu, is off as Arc's command bar offers none there.
- **`validateMenuItem`**, at `let little = [`: As seen in Arc: a Little window has no sidebar, Library, Archive or closed pages to bring back. Its Library, Downloads and Media items are off as Ody's own: Arc's weren't read.
- **`validateMenuItem`**, at `let incognito = [`: As seen in Arc: an incognito window's menus have Extensions, Library, Downloads, Archive and Clear Today off; its Library still opens from the sidebar. Ody's own: Media goes with the Library item.
- **`validateMenuItem`**, at `let spaces = model.state.spaces`: As seen in Arc: the window's Space is ticked.
- **`validateMenuItem`**, at `case #selector(revealCurrentTabInSidebar(_:)): model.selectedTabID != ni…`: As seen in Arc: off while a Peek shows.
- **`validateMenuItem`**, at `case #selector(toggleSpaceManager(_:)): model.spaces.count > 1`: As Arc's: only among several Spaces.
- **`validateMenuItem`**, at `case #selector(rename(_:)): model.selectedTabID.map { !model.state.isFav…`: Ody's own: off on a Favorite, which has no row; Arc's wasn't read there.
- **`validateMenuItem`**, at `case #selector(duplicate(_:)):`: As Arc's: off while the selection holds a folder.
- **`validateMenuItem`**, at `case #selector(openExtensionsPicker(_:)): model.canShowSiteControls`: Ody's own, as its Site Controls button; Arc's wasn't read.
- **`validateMenuItem`**, at `case #selector(copyCurrentURL(_:)), #selector(copyCurrentURLAsMarkdown(_…`: Ody's own: with no tab Arc's stays on and offers to share the Space.
- **`validateMenuItem`**, at `case #selector(copyCurrentURLAsQuote(_:)):`: As Arc: on the engine's cached selection alone, which outlives a navigation.

## Sidebar store

`ui/Sources/Ody/SidebarStore.swift`, retired in brief 41

- **`SidebarStore`**: Holds the sidebar state and the open windows. Every edit goes through it, so windows reconcile and a save follows 2.8 s later. Title and URL write-backs ride on the next save.
- **`lastFocusedSpaceID`**: As Arc's: the Space of the last key global window, kept with none open for the next window to open on.
- **`quitting`**: Set once quitting is certain.
- **`closing`**: Pages asked to close, by page ID, until the page reports closed or kept.
- **`urlLocks`**: As Arc's `WebContentState`, by page ID: the address a page was last seen at and its lock.
- **`deletingSpaces`**: By Space ID: each Space being deleted waits for its own pages.
- **`topBarColors`**: One for the app, as Arc's.
- **`showShortcut`**: Settings ▸ Shortcuts on a binding.
- **`resetMissingProfiles`**: Arc's launch check: a Space whose profile the engine no longer has goes to the default profile, and nothing else changes. The default profile is never missing, as Arc takes it for granted, nor is one whose name is still to be handed over: the engine lists that one only once it has loaded it. Returns the Spaces' names.
- **`handProfileNames`**: The engine owns profile names, as Arc's does. Once, it takes those an older sidebar.json kept and a new install's "Personal", as Arc names its default profile once.
- **`deleteProfile`**: As Arc: never the default profile, and the UI offers it only for a profile without a Space. Every window lets go of the profile first, as ADK does, so the engine can delete its data at once.
- **`routesToLittleWindow`**: As seen in Arc: a route to Little Arc sends a link from another app there, and a link with no route goes there while "Links from other apps open in Little Arc" is on, else where the default says.
- **`routedSpace`**: Where Air Traffic Control sends a link from another app: the first matching route's Space, else the Default's. As seen in Arc, a route or Default whose Space is gone goes to `recent`, the Most Recent Space.
- **`routedSpace`**: As Arc's lookup for a page already in the app, which never reads the Default: only a matching route moves it, and one to Most Recent Space, to a Space that is gone or to the Space it is in moves nothing.
- **`routesInAppLinkToLittleWindow`**: As Arc's lookup for a page already in the app: a matching route to Little Arc, whatever its inner destination.
- **`savedFavicon`**: The last favicon a tab's page showed, for a tab or Archive entry without a page.
- **`setSavedFavicon`**: The cache isn't observed, and a row showing a removed favicon has nothing else to redraw for.
- **`archivePage`**: From a reconcile or a window closing, where an edit can't be nested; the save rides on the enclosing one.
- **`startLittleAutoArchive`**: As Arc's sweep of its Little windows, a second after launch and every 300 s.
- **`archiveIdleLittlePages`**: As Arc's, by container: one whose window didn't come back after the last quit is swept too, by the dates its record kept. Ody's own: its rows are filed under Little Arc, where Arc's source for them is unknown.
- **`autoArchive`**: A tab with a live page is closed as the user would, so a `beforeunload` handler can keep it, as Arc's idle unload lets a page stay; the rest are archived outright.
- **`removeWindow`**: As seen in Arc: a Little window's pages are archived as it closes. Then, as Arc's `WindowsData.clean`, the containers with no window go, their tabs unarchived: this window's own, and one a window left at the last quit without coming back. Nothing is closed at a quit, so nothing goes then.
- **`visibleProfiles`**, at `if importProfiles.pending.contains(id), state.profile(id) == nil { retur…`: Chromium lists a Profile before creation returns. Keep it out of Settings and menus until commit.
- **`restore`**: The file as last saved is kept as a copy, as Arc's is, so edits still waiting for their save are not; then the backup's bytes replace the file and nothing is saved after, so the relaunch starts from them.
- **`CloseRequest`**: Who asked a page to close: the user, from a window and maybe with other tabs at once, or the auto-archive sweep.
- **`ClosingSpace`**: The Space's pages still closing, by page ID; one that stayed keeps the Space.

## Session restoration client

`ui/Sources/Ody/SharedWindowsFeature/SessionRestorationClient.swift`, retired in brief 41

- **`SessionRestorationClient`**: Arc's `SessionRestorationClient`: the engine tab each sidebar item had in each window and profile, so the pages the engine restores from the last session find their items. Kept in Arc's `StorableSessionRestorationData.json`, with Ody's profile ID where Arc's context ID is.
- **`lastSession`**: As read at launch: the last session's tabs.
- **`owner`**: Arc's `getTabOwnerId`: the item whose tab had `sessionID` in the last session, in the window's own browser first.
- **`Mapping`**: Arc's dictionary encoding: keys and values one after another in `keysToValues`.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Command views and native code

From `MainMenu.swift`, split into `Features/Commands/macOS/Menus/MainMenu.swift` and a file for each menu beside it.

- **`ApplicationMenu.add`**, at `app.addItem(`: As Arc's item, whose key is one no keyboard has.
- **`MenuBuilding.newTabItem`**: In File and in Tabs, as Arc's.
- **`FileMenu.add`**, at `file.addItem(`: Arc's own action: AppKit gives a `performClose:` item an alternate, Close All.
- **`FindMenu.add`**, at `(`: Arc's tag 0, which no handler answers.
- **`TextMenus.add`**, at `let spelling`: AppKit's own text commands, with the keys and tags of Arc's nib.
- **`SplitViewMenuItems`**, at `var panes`: Hidden with their keys kept, as in Arc's menu. The numbered IDs are Ody's own: Arc builds its own.
- **`ViewMenu.add`**, at `let zoomAlternates`: The alternates are hidden with their keys kept, as in Arc's menu, which has the ⌘= one twice.
- **`DeveloperMenu.add`**, at `let f12 = item(`: Hidden with its key kept, as in Arc's menu.
- **`DeveloperMenu.add`**, at `developer.addItem(.separator())`: Arc's is in its own developer menu, under Sidebar Banner Simulation.
- **`DeveloperMenu.add`**, at `developer.addItem(item("Simulate Time Away", #selector(ApplicationDelegate.simulateT …`: Ody's own, as the user back from two minutes away: Arc's menu simulates only the banners.
- **`ViewMenu.add`**, at `let exit = item(`: Arc's item for an Escape the page leaves, last in its View menu and not shown there.
- **`TabsMenu.add`**, at `let expandPeek = item(`: As Arc's Open Little Arc or Peek in…, which its menu shows only while there is one.
- **`TabsMenu.add`**, at `var hidden = [`: Hidden with their keys kept, as in Arc's menu and as the items of its Hidden Shortcuts menu. The same titles as the two above, as Arc's: Settings names the second of a pair the alternate.
- **`TabsMenu.add`**, at `hidden.append(`: Ody's own: Arc's Favorite Tab is a command of its command bar alone, and this item is what gives it to Ody's.
- **`ArchiveMenu.add`**, at `let back`: The alternates are hidden with their keys kept and the same titles, as in Arc's menu.
- **`HelpMenu.add`**, at `let troubleshooting`: As seen in Arc: its rows are the window's, off while no browser window is main.
- **`MenuBuilding.item`**: The ID and the priority are the item's in Arc's menu, and make it a bindable action whose default is the key here.
