# Window model decisions

Ody implementation notes. `WindowModel` holds one window's selection over the
shared sidebar state and the pages the window shows. A page exists only once
its tab was shown in a window; there is one live page per tab across windows,
and it moves to the window that shows it.

The source carries no comments, so the decisions, Arc observations and
workarounds that stood beside its members are kept here, by member name. They
were moved out of `ui/Sources/Ody/WindowModel.swift` on December 25, 2026 with
their wording unchanged, and grouped by the feature the member serves. "As
Arc's" names the Arc type or member a decision mirrors, "as seen in Arc" a live
observation, and "Ody's own" a choice made where Arc's behavior is unknown.
An entry with "at" belongs to the statement quoted after it inside that member.

When a member moves into a feature controller, move its entry to that
feature's notes and delete it here.

## Window

- **`lastActiveDates`**: When this window last showed a tab and when a tab was made through it, as Arc's per-window `itemLastActiveDates` and `itemCreatedDates`, which order its empty command bar.
- **`queuedHotkey`**: Arc's `WindowState.queuedHotkey`: the menu item a consumed shortcut asked about, while its toast is up.
- **`coversWindow`**: Something over the whole window that takes its clicks.
- **`ExtensionPicker`**: Arc's `ExtensionPickerState`, plus which Site Controls button took it.
- **`others`**: As seen in Arc: a Blank Window offers only its own tabs.
- **`markShownViewed`**: Arc's pass each minute over what a window shows.
- **`holds`**: As seen in Arc: a background tab's toast stays while the pointer is on it, looked at again every five seconds. Whether Arc's other toasts do is unchecked.
- **`dismissToast`**: The wait ends with the toast, as Arc's does.
- **`setSidebarMode`**: As seen in Arc: the window's mode changes, and with it the one a new window takes.
- **`wait`**: Arc's `showDismissConfirmation`: a second for an Escape, and nothing seen on the card meanwhile.
- **`reconcile`**, at `for tabID in Array(lastActiveDates.keys) where state.tree.tab(tabID) ==…`: Ody's own: Arc's last-active dates were never seen to be removed.

## Pages and their events

- **`settledLiveTitles`**: Last settled live title for a pinned tab whose page has left its address, held steady while loading.
- **`pagesConsumingEscape`**: Arc's `isActivelyConsumingEscapeStatus` at `consuming`: pages that took the Escape key down now being typed.
- **`sidebarMode`**: As Arc's `WindowState.sidebarMode` and width: the window's own, saved with it.
- **`permissionRequests`**: By page, as Arc's ADK keeps `pendingPermissionRequests`; the engine sends one at a time, while the page is front.
- **`extensionRequests`**: By page, as Arc's ADK queues an install consent on its page.
- **`webDialog`**: The engine's dialog shown over this window, as Arc's `currentWebDialog`: one that comes while another is shown is never shown, and its page waits until it closes some other way.
- **`browsers`**: By profile, as ADK keeps a browser per window and profile: from the window's first page in the profile on.
- **`findInPage`**: By page: the find bars this window has open.
- **`findInPageQuery`**: Arc's `WindowState.findInPageQuery`: what was last put in this window's find field. In memory only, as seen in Arc, where a window back from a relaunch opened its find field empty.
- **`claimedBrowser`**: The browser the engine made for this Little window's page, claimed as the window's own appears.
- **`presentedPages`**: The pages of the tabs the window shows, the focused pane's first.
- **`frontPage`**: What the toolbar commands act on: the Peek while one is shown.
- **`dialog`**: Over the whole window as Arc draws it, so a tab's own page can ask while its Peek is up.
- **`extensionRequest`**: Over the whole window, as a dialog is. Ody's own: it waits with its page while another tab is shown; what Arc does with it on a tab switch is unknown.
- **`awaitsPage`**: The selected tab's page is on its way: being made, or a restored one.
- **`title`**: A pinned tab whose page has left its address reads "/ live title", as in Arc; a Favorite, whose tile has no text, gives the window the live title as Arc's does. Ody's own: the live title is the last one a finished load gave, and the address's host until one has.
- **`title`**, at `return state.isFavorite(tab.id) || state.splitViewID(containing: tab.id)…`: As seen in Arc: a split's pane shows no "/".
- **`favicon`**: The live page's favicon, wherever the page lives, else the saved one, as Arc shows it.
- **`liveSubtitle`**: As Arc's `liveItemSubtitle`: a Live Folder row's PR, while its page is on the PR or one of the PR's pages.
- **`addExtension`**: As Arc: the Chrome Web Store's extensions page in a new tab.
- **`manageExtensions`**: As Arc's Manage Extensions…: Chrome's page in a new tab.
- **`ensureBrowsersCreated`**: As Arc's `ensureBrowsersCreated`, as the window appears: its browser in every profile it has a Space of.
- **`ensureBrowsersCreated`**, at `for profileID in little.map({ [$0.profile] }) ?? Array(Set(spaces.map(\.…`: As Arc's `ensureBrowsersCreated`: a Little window adds its one profile.
- **`trackToolbarPage`**: As Arc's `updateTopBarTrackedContent`: the window's visible pages, its Peek's among them, while their toolbar is shown.
- **`webContentDidConsume`**: As Arc's `onWebContentsDidConsumeShortcut`. A shortcut whose binding prompts shows its toast and waits, and the same one consumed again while the toast is up runs its menu item, which the page has had first both times. Another shortcut takes the toast and the wait, and a key with no modifier is nobody's shortcut here.
- **`webContentDidConsume`**, at `if keyCode == kVK_Escape {`: As Arc's `webContentDidConsumeKeyboardInputEvent`, which takes every Escape. Chromium reports an Escape's char as consumed whoever had its key down, so the key down tells a page that takes Escape apart and the char alone asks: one press counts once.
- **`separatePage`**: As Arc's `resetTabToSavedURL(_:shouldSelect:shouldSeparateCurrent:)` with both set, a tile's ⌘-click: the page this window holds leaves for a new tab at the top of the shown Space and the Favorite loads its saved address again. One with no page here is only selected. The toast shows with the sidebar too, as Arc's does on this path. Ody's own: the new tab's name follows its page, where Arc stores the page's title as the tab's own name.
- **`audio`**: Whether the tab's page plays sound and is muted; nil while it has no page.
- **`toggleMuted`**: As Arc's `toggleMuted`: the live page's sound, and the tab's saved status for its next page.
- **`toggleMuted`**: As Arc's `toggleMuted` for several: all muted when any page isn't, else all unmuted, each saved.
- **`release`**: Lets go of the page for `tabID` without ending it. Another window takes it over this way.
- **`current`**: As Arc, whose page state is locked and on the tab's saved address before the engine has made the page and before the page's first commit.
- **`hasPage`**: As Arc's ingest, in one step: the last window to select a tab takes its page from the window that holds it, or the page still being made from the window making it. Whether any window holds the tab's page or is making it.
- **`ensurePage`**, at `if askingToClose, holder != nil || maker != nil { return }`: Ody's own, as Arc's wasn't seen: a closing window that is shown a page to ask about takes none back.
- **`leavePage`**: As seen in Arc: the page of a pinned tab or Favorite deselected here stays with a window that still shows it, and that window keeps it selected. False with no such window.
- **`takeExtensionRequests`**: The engine's question isn't tied to the window that showed it, so it goes where its page goes.
- **`keepFrame`**: Asked before the page leaves, while it still draws here, and not waited for, as Arc's ingest does. An engine can answer at once, so the frame is kept a turn later, when the page has left or stayed.
- **`listen`**: The stream has one consumer, so a page gets one loop for its life, delivering to whichever window holds it.
- **`listen`**, at `page.canNavigateExternally = { [weak store] direction in`: As Arc's `webContentCanExternallyNavigate`: only back, by the page's tab in the window that holds it.
- **`listen`**, at `page.navigationPolicy = { [weak store] url, disposition in`: As Arc's `decidePolicyForWebContentFrameNavigation`: by the window that holds the page.
- **`listen`**, at `if case .pictureInPicture(let event) = event {`: The app's one window for it, whichever window holds the page, or none any more.
- **`listen`**, at `for window in store.windows where window.webDialog === dialog { window.w…`: The engine closes a page's dialog after the page, when no window holds it any more.
- **`showSavePasswordPrompt`**: As Arc's `showSavePasswordPrompt`: a sheet on the page's window, named after the page's address, and a cancel when the page has no window. The sheet outlives its tab, as Arc's.
- **`showSavePrompt`**: As Arc's `showSaveCreditCardPrompt` and `showSaveAddressEntryPrompt`: a sheet on the page's window with Arc's text, naming no site, and a cancel when the page has no window.
- **`page`**: A tab's page or a Peek's.
- **`showPage`**: As for a page that asks to be shown: its tab, or the tab its Peek is over.
- **`handle`**, at `if case .closed = event, store.quitting { return }`: As Arc's quit recording: pages that unload on quit leave the sidebar as it is.
- **`handle`**, at `if case .beforeUnload = dialog.kind, page?.id != pageID, peek?.id != pag…`: As Arc: a page asks to be shown first, and a "Leave site?" its window still can't show leaves unasked.
- **`page`**: As Arc's thumbnail listener: every thumbnail is kept as its page's snapshot, then goes to the toolbar's colours, which sample a shown page's. An incognito page's too: as seen in Arc's defaults, its host's hash and colour are cached like any other's.
- **`handle`**, at `if direction == .back { goBack(page(id: pageID)) }`: As Arc's `onNavigateExternally`: only back has anywhere to go.
- **`handle`**, at `return openLittleWindow(.internalLink(url), nil)`: As Arc's `littleWindow(profile: nil)`.
- **`observe`**, at `if page.hasFocus, presentedTabIDs.contains(tabID), selections == selecti…`: As Arc's `onDidFocus`: the pane whose page takes the keyboard is the focused one. A page the window gave the keyboard itself, before it selected another, isn't followed.
- **`settledTitle`**: As Arc: a tab's title stays untouched while a page loads or fails. Ody's own, where Arc gives a tab with no saved title one at once: such a tab waits too, so it shows its host steadily instead of flashing URL titles.
- **`save`**: As Arc: a page that has loaded with no favicon clears an unpinned tab's, and a tab that keeps its address never loses its own.
- **`save`**, at `if let flow = store.outlookSignIns[tabID] {`: The authorization tab belongs to this profile. Keep its transient Microsoft URLs out of the sidebar.
- **`save`**, at `guard sidebarContext != .incognito else { return }`: As seen in Arc, which keeps no favicon of an incognito page.
- **`pageEnded`**: A Favorite's page that ends leaves the tile, as a pinned tab's leaves its row, unless Remove Favorite asked for the close.

## Selection and recent tabs

- **`WindowModel`**: A window's selection over the shared sidebar state, and the pages it holds. A page exists only once the tab was shown here; one live page per tab across windows, and it moves to the window that shows the tab.
- **`selectedTabIDs`**, at `for tabID in selectedTabIDs.values {`: A close's replacement in a split is the pane the window comes back to, as one clicked is.
- **`sidebarReveals`**: Counts the asks to bring the selected tab's row into view.
- **`modalItemSwitcher`**: As Arc's `WindowState.modalItemSwitcherPresentation`: the ⌃⇥ switcher while it is up.
- **`previousTabID`**: Arc's `previouslySelectedItem`, which its `recentTabDidExpire` clears five minutes after it was last set.
- **`deselectedTabIDs`**: Arc's `deselectedItemIDs`: pinned tabs closed and Favorites deselected here, until selected again.
- **`referrerSelections`**: Arc's `nextItemToSelect` of a close back to the referrer, by the closing tab.
- **`moveExtensionPickerFocus`**: As Arc's: the neighbour, round the ends, and the first with none ringed.
- **`selectableTabs`**: As Arc's `selectableItemInfo`, whose root for a split's tab is the split: a split counts once, as the pane this window focuses in it.
- **`shareThisTab`**: As Arc's `onDidClickShareThisTabButton`: the tab is selected, then the share switches to it.
- **`select`**, at `if !keepingMultiSelection { multiSelection = SidebarMultiSelection() }`: As Arc's `selectItem(params:)`: any selection ends the multi-selection, even of a row already in it.
- **`select`**, at `cancelSpaceCreation()`: Ody's own, as for a Space: a tab chosen with the Create a Space panel open closes it. Arc keeps the panel under the ⌘T bar; what it does once a tab is chosen wasn't seen.
- **`noteSelection`**: As Arc's `selectItem(params:)`, whatever made the selection: the item shown before becomes the previous one, or none when nothing was; the new one is no longer deselected; the opener pool lets go of the group when the selection leaves it, and narrows to a pinned tab or Favorite of it.
- **`multiSelectedItemIDs`**: Visible rows in the shown Space that are multi-selected (tabs and folders), in display order; none until there are two.
- **`multiSelectedTabIDs`**: Arc's multi-selection as tab-only actions (Copy Links, ⌘W) take it: the selected tab rows in row order; none until there are two. Ody's own: a split and its panes don't join.
- **`toggleMultiSelection`**: As seen in Arc's ⌘-click: a row joins the selection or leaves it, and the page stays. The selected tab leaves for another member, which is shown; alone, it stays. Ody's own: the first member in row order is shown.
- **`extendMultiSelection`**: As seen in Arc's ⇧-click: the visible rows from the anchor to this one in its section, in place of the last range. Ody's own: a range across the pinned and Today lists does nothing, as Arc's first click across does.
- **`focusedTabID`**: As seen in Arc: a window comes back to the pane it focused in a split, and to the last pane of a split it hasn't shown. Arc's stored `focusItemID` isn't kept up to date and isn't read here.
- **`markViewed`**: As Arc's `selectItem`: a tab the window shows by a selection is stamped for the window and for itself.
- **`recentTabIDs`**: As Arc's `sortedLastActiveOrNewestItemIDs` under its switcher's filter: the tabs this window showed or made, newest first behind the one it shows, in the window's profile and whatever their Space.
- **`recentTabIDs`**, at `tabIDs.removeAll(where: deselectedTabIDs.contains)`: As Arc's list: a pinned tab or Favorite closed here stays out until it is selected again.
- **`highlightAdjacentRecentTab`**: As Arc's `onHighlightAdjacentRecentTab`: the command bar closes and the switcher comes up over the recent tabs, or not at all with none. The shown page and its Peek's are asked for a fresh thumbnail, the others have their last.
- **`dismissModalItemSwitcher`**: As Arc's `dismissModalItemSwitcher(itemToSelect:)`: a commit selects as a click on the tab would, its Space first when it is in another.
- **`updateModalItemSwitcher`**: As Arc's `updateModalItemSwitcher(confirmedItemIDsToClose:)`: once a tab has closed, the list is built again without it, and the switcher goes with its last card. Only its close path calls it, so the card of a pinned tab or Favorite that was only deselected stays until then.
- **`selectAdjacentTab`**: Wraps at either end. With no selection, forward selects the first tab and backward the last.
- **`showSelected`**: On becoming key, the selected tab takes its page back from the window that holds or is making it.
- **`selectedRowID`**: The selected tab's row, which is its split's for a pane.
- **`duplicateSelection`**: As Arc's `duplicate:`: the multi-selection, else the selected tab, or its split whole.
- **`deselecting`**: As Arc: a close of several picks the next selection up front, so a tab of it shown later by its "Leave site?" leaves none.
- **`deselect`**: A Favorite's page stays as it is, hidden, as Arc keeps it.
- **`nextSelection`**: As Arc: the opener's group first; else the tab shown before, where a deselect stops; else a Today tab's row above, else below, never crossing into pinned; else the window's most recently active tab that still has its page here.
- **`excluded`**: As Arc: a deselected item is passed over, and a deselect only looks back.
- **`openerSelection`**: As Arc's: a tab it opened right above or below it in Today; then, while the window's opener pool holds it, the next tab below from the same opener; then the tab shown when it was made, if still in the pool.

## Navigation, routing and new pages

- **`placeholders`**: Last frames of pages that left for another window while their tab stayed selected here.
- **`openSaveDeclines`**: Ody's own, as Arc's is unknown: a save sheet still up when its window closes is declined, so the engine isn't left waiting on a tab that moved to another window.
- **`openWindow`**: Opens another window on this one's Space with the tab selected; the tab's page follows it there.
- **`openURLInNewWindow`**: A link's new window from a window with a sidebar of its own, which holds none of another window's tabs.
- **`openerPool`**: Arc's `referrerPool`: the tabs of the opener group being worked through here.
- **`departures`**: By tab, the page that last left this window for another and when, as the creation date of Arc's placeholder content.
- **`canNavigateBackToReferrer`**: Arc's `canNavigateSidebarTabBackToReferrer`: a Today tab outside a split view whose opener is still in the window's sidebar, in whichever Space of it.
- **`canGoBack`**: Arc's `canNavigateWindowContent`, back: the page's own history, else its tab's referrer.
- **`goBack`**: Arc's `navigateWindowContent`, back: the page's own history first, else its tab closes as ⌘W closes it and the referrer is selected.
- **`openExtensionsPicker`**: As seen in Arc: Site Controls with the first extension ringed.
- **`liveURL`**: Where the tab's page is now, wherever it lives, else its saved address.
- **`toggle`**: As Arc: allowed becomes blocked and anything else allowed, with no reload.
- **`openAllSiteSettings`**: As Arc: in a Peek over the tab (arc-site-controls.md §1).
- **`place`**: A page the engine made itself, as an extension's `chrome.tabs.create`. Ody's own: at the top of the shown Space when it is the profile's, else of the profile's first; where Arc puts one is unknown.
- **`openRoutedLink`**: As seen in Arc: a new tab every time, even where one is at that URL. Ody's own for a background one, whose selection in Arc wasn't read: it stays behind, and the window where it is.
- **`openDroppedLink`**: As seen in Arc: a link dropped in the list is a tab at the line, its page loaded in the background.
- **`openDroppedLink`**: As seen in Arc: a link dropped on a split's cell is its first pane, loaded in the background, and the split isn't selected. From the cell's right half it is the last, LIKELY as a dropped tab.
- **`present`**: One toast at a time, for as long as Arc shows its kind; a new one takes the place of the one that is up.
- **`editShortcut`**: As Arc's "Edit the shortcut": the toast goes, and Settings opens on the binding.
- **`duplicate`**: As seen in Arc: the copy isn't selected, and its page loads at once in the background, a clone of the tab's live page with its history.
- **`duplicate`**, at `holder.install(clone, for: copyID)`: As Arc's clone: unmoved, with the window holding the source page, and a window showing the copy takes it.
- **`navigationPolicy`**: Arc's `navigationAction(for:to:)` for a pinned tab or a Favorite: in a split view its links navigate freely, as an unpinned tab's. Hosts, not origins: Arc peeks example.com → www.example.com and navigates an http → https change in place. The Peek setting is not asked, as in Arc: it only picks a Peek or a tab for the page a link turned away opens.
- **`opensInAnotherApp`**: As Arc, which hands a link another app opens to that app before it asks the tab's rules or the route. Here the engine hands it over once the link navigates.
- **`updateURLLock`**: As Arc's `onWebContentURLUpdated`: the lock follows the page's committed address, from the one it leaves, and the first one it leaves is the tab's saved address, where Arc's page state starts.
- **`install`**: As Arc, whose ADK observes a page with `.initial`: what the page already shows counts, since tracking only reports changes and a page opened by script may have its title before it arrives here.
- **`backgroundPagePolicy`**: As Arc's placement for a background page, asked before the engine makes it: with ⌘⌥ among the keys held and its switch on, a Little window, whose page the engine makes in a browser of its own. Ody's own: not from an incognito window, where Arc's Little window claims no browser and its page runs unseen.
- **`decidePolicy`**: As Arc's, asked before the engine makes a page: placement first, where a popup, a Shift-click, a split and a Little window are never routed, then the tab's own rules (`navigationAction(for:to:)`), then the route.
- **`decidePolicy`**, at `if disposition != nil, !isInSight(pageID) { return .ignore }`: As Arc, before placement: a page out of sight opens no page.
- **`policy`**: As Arc's placement: ⌘⌥ a Little window, and with ⌥ among the keys held a split, made in `place`. Ody's own in a Little window, as its ⌘-click there: the page it shows goes there.
- **`decidePolicy`**, at `return route(for: url, from: tabID) == nil ? navigationPolicy(for: tabID…`: As Arc's `.createNewTab(S)`, which makes a link in the tab a new page in front: the tab keeps its own.
- **`routedPolicy`**: As Arc's `.createNewTab(S)`: routed to a Space of another profile, the engine makes no page, and the address opens there afresh, with no Referer, once the engine has its answer.
- **`routedPolicy`**, at `if routesToLittleWindow(url, from: tabID) { return .littleWindow }`: As Arc's `.createNewTabInLittleArc`, answered `littleWindow` whatever the request: the engine makes the page in a browser of its own, with the request's Referer.
- **`asksRoute`**: As Arc's `navigationAction(for:to:)`: a tab that doesn't keep its address, or any tab in a split view, asks the route for every link, and a pinned tab or Favorite for one its rules turn away. Ody's own: no route from an incognito window, where Arc's wasn't read. A Little window's links have their own rules (`littleLinkPolicy`).
- **`route`**: As Arc, from the Space in front. Ody's own: the profile compared is the opener's, which is the Space in front's for any page in sight; for a page out of sight navigating itself, Arc's would put a page of one profile into a Space of another. A route to Little Arc is none here, as Arc's for a page the engine has made.
- **`place`**: As Arc; a Shift-click arrives as the page's own new window, and the engine's, as its page menu's Open Link in New Window, opens a window on this Space with the page as its selected tab. A page from an Archive Peek has no tab to join, and the top of the shown Space is Ody's own.
- **`place`**, at `if isLittle, disposition == .backgroundTab || disposition == .splitView…`: As seen in Arc: a ⌘-click or middle click in a Little window loads in the page it shows.
- **`place`**, at `if inWindow, insidePeek || sidebarContext != .global {`: As Arc's `createTabInNewWindow(url:isIncognito:)`: only the address goes, and loads afresh there.
- **`place`**, at `$0.openInSplitView(tab.id, beside: openerID, in: spaceID)`: As seen in Arc: the new page is the last pane, also in a split the opener is already in.

## Spaces and profiles

- **`spaceCreation`**: As Arc's `WindowState.spaceCreationState`: while it is open the window shows nothing selected.
- **`spaceStyleEditor`**: As Arc's `WindowState.spaceStyleEditorPresentation`.
- **`spaceStyleEditorPresetPage`**: As Arc: the window keeps the editor's preset page, for every editor it opens.
- **`collapsedPinnedSpaces`**: As Arc's per-window `spacesWithCollapsedPinnedSections`: the Spaces whose pinned tabs this window folds away.
- **`awaitedRestoration`**: A restored window's wait for the engine's restored pages in its Space's profile, with the tab it showed.
- **`globalWindow`**: The global window a Blank Window's tabs go to for a Space, opened when there is none.
- **`spaces`**: The Spaces the window pages through: the global sidebar's, or the one of its own container.
- **`profileID`**: The selected tab's profile, else the Space's: whose extensions the window shows.
- **`shownProfileID`**: As Arc's `focusedProfile`: a Little window's own profile, whatever its hidden Space's is, else the shown Space's.
- **`profile`**: As Arc reads a Little window's pages: all of the window's own profile, also one a profile switch left running in the profile before.
- **`profiles`**: The engine's profiles in its order, read when asked, as Arc's menus list them.
- **`context`**: As ADK's `browserContextID(for:)`: an incognito window's pages are its profile's incognito context's.
- **`loadExtensions`**: Read as a Space is shown, so the engine has reported its profile's by the time the Extensions menu opens.
- **`newTab`**: As Arc: at the top of the Space's unpinned tabs.
- **`viewSource`**: As Arc's ⌥⌘U: a new tab at the top of the Space, not the engine's view source, which opens after the page.
- **`viewHistory`**: As Arc: Chromium's History page in a new tab at the top of the Space, in the Space's profile.
- **`refreshProfileState`**: An answer for a bar that has closed or taken another profile is dropped.
- **`moveItems`**: As seen in Arc: several items land in their order, and without the shown tab among them the window stays and says where they went. From a Blank Window, as Arc's `moveItemsToGlobalDestination`: the items keep their IDs and live pages and go into the window `globalWindow` picks, which comes forward. It shows the Space and the tab only when the tab was the one shown here. As seen in Arc, no toast, and this window stays, empty or not, unless `closingWindow` (Arc's `hasCloseWindowIntent`, the header's Move to…). As Arc's `beginMoveItems`, a Space of another profile asks first, and as seen in Arc on that window, which comes forward for it; a sheet there is Ody's own.
- **`crossesProfile`**: Ody's own, as Arc's wasn't seen: a folder with no tabs has nothing to load again, so it isn't asked about.
- **`announceBackgroundTab`**: As Arc's background tab affordance: only with the sidebar hidden. Ody's own: also with it shown for a tab in a Space the window doesn't show, as a routed link's, whose row is out of sight.
- **`selectAdjacentSpace`**: As seen in Arc: wraps at either end, and never into the Library. As Arc's `canWrapAround`, a drag paging Spaces stops at the first and the last.
- **`selectSpace`**: Ody's own: out of the Library, as a swipe to the Space goes.
- **`selectSpace`**: As seen in Arc: switching to an empty Space doesn't open the command bar.
- **`selectSpace`**, at `multiSelection = SidebarMultiSelection()`: As seen in Arc: a Space switch ends the multi-selection.
- **`beginSpaceCreation`**: Arc's Create a Space panel, on the window's Space's profile, after `spaceID` or, as Arc's `.absolute(-1)`, at the end. As Arc, it leaves the Library and changes neither the Space nor the selection. As seen in Arc, the Library's + of a window with a sidebar of its own does nothing.
- **`spaceCreationIndex`**: Where the panel's page and dock item sit among the Spaces: where the Space will go.
- **`cancelSpaceCreation`**: As Arc: a cancel during the splash still makes the Space, without showing it.
- **`triggerSpaceCreation`**: As Arc's `didTriggerCreateSpace`: the panel plays its splash, then `completeSpaceCreation` makes the Space, at once with Reduce Motion.
- **`completeSpaceCreation`**, at `guard let profileID = state.profile(creation.profileID)?.id ?? space?.pr…`: Ody's own: a profile deleted while the panel was open gives way to the window's Space's.
- **`inheritCollapsedPinnedSpaces`**: As Arc: a new window starts with the collapsed sections and expanded folders of the window it came from.
- **`expandAncestors`**: As Arc's `WindowData.recursivelyExpandParents(for:)`: expands every enclosing folder (and uncollapses the Space's pinned section) so `id` is directly visible.
- **`newSpaceFromFolder`**: As Arc's `newSpaceFromFolder(itemID:)` reads: the window goes to the new Space, with no toast and nothing for Undo. Ody's own, as Arc's wasn't seen: a tab shown from the folder stays shown there.
- **`showSpace`**: As Arc's `acceptTabListDrop`, which focuses the Space dropped in: a release on a Space's icon gets there before the hover has switched to it.
- **`confirmingProfileChange`**: Arc's `maybeMove` before a drop: items a drag takes into a Space of another profile ask first, and as a page can't change profile their pages close, to load again in that one. As Arc's `deleteAndReloadWindowContentsFor`, the last of them is then selected, which a drop within a profile never is.
- **`theme`**: The theme the window draws a Space in: while its editor is open, the one the editor makes.
- **`presentSpaceStyleEditor`**: As Arc's `presentStyleEditor`: from the editor's state built from the Space's theme. Ody's own: the window shows the Space first, as it does for the icon picker.
- **`updateSpaceStyleEditor`**: A change in the open editor. What it returns is the state Arc files an "Update Theme" undo step for.
- **`dismissSpaceStyleEditor`**: As Arc: the theme is written as the editor closes, however it closes, and there is no Cancel.
- **`createProfile`**: As Arc: the new profile has its Favorites and site searches from the start, and Settings selects it.
- **`setProfile`**: As Arc's `didSetProfileForSpaceIDs`. A page can't change profile, so the Spaces' pages go with nothing kept and each tab loads again in the new profile once selected, at its saved address. A window showing a moved Space selects its bottom-most unpinned tab. Arc leaves the pages another window holds alive in the old profile and blank; in Ody a tab has one page, which goes wherever it is. Ody's own: an open command bar, which searches the old profile, closes.
- **`forgetProfile`**: Before a profile is deleted: its Favorites' pages and the window's browser and omnibox for it.
- **`deleteSpace`**: As Arc: every live page of the Space closes at once as the user would; the ones that ask come forward one after another, and any that stays keeps the Space. Its Peeks go without asking or an entry; Arc runs their handlers and unloads them, Ody drops them. Then this window moves to the neighbor above, else below.
- **`deleteSpace`**, at `store.deletingSpaces[spaceID] = ClosingSpace(id: spaceID, window: self,…`: As Arc: the window stays where it is, and a page that asks to leave comes forward itself.
- **`removeSpace`**: As Arc: the step is this window's alone, whether it shows the Space is read once the pages have closed, and the toast shows on a redo too.
- **`turnSpaceIntoFolder`**: As Arc's `turnSpaceIntoFolder` reads: a Space of another profile asks first, as a move does, the window goes to the destination, and the toast and Undo follow. Ody's own, as Arc's wasn't seen: a tab shown from the Space stays shown, and one that changes profile loads again.
- **`spaceID`**: As seen in Arc: Expand follows Air Traffic Control and moves the live page, with a new tab even where one is at that URL. Across profiles Arc opens no Peek; a page that got there since loads afresh, Ody's own.
- **`case`**: As Arc: an undo with the editor open on the Space sets the theme and starts the editor over from it.
- **`case`**: As Arc's `undoTurnSpaceIntoFolder` reads: the Space is back and the window goes to it. Ody's own, as Arc's wasn't seen: a tab shown from it stays shown, and one that changes profile loads again.
- **`case`**: As Arc's move undo reads: the items back where they were, and a redo moves them again. Ody's own, as Arc's wasn't seen: the window follows the tab it shows, and pages that change profile load again.
- **`case`**: As Arc: the window shows the Space only if it was showing it at the delete, no tab is selected and nothing loads.
- **`profileMissing`**: Ody's own timing: Arc brings the Space back on its deleted profile, crashes once one of its tabs loads, and moves it to the default profile with this alert at the next launch.
- **`case`**: As Arc: a redo is a delete again, so a Space with tabs asks again.
- **`perform`**, at `guard state.space(spaceID) != nil else { return }`: Ody's own: a redo that ends with the Space still there, waiting for the dialog or its pages, files a step to take away once the redo is over. Arc's leaves one that does nothing.
- **`clearTabs`**: As Arc's Clear: the Space's unpinned tabs but the selected row, which goes too when it is the last. ⇧⌘T brings the last selected back first, as Arc's did.
- **`reconcile`**: After a state edit: selections, placeholders and pages of tabs or Spaces that are gone go too.
- **`routedSpaceID`**: As Arc's routed container: a link routed to a Space of the opener's profile goes there when no Peek takes it, a background one too. As seen in Arc: a popup goes there as well, a pinned tab's or Favorite's with no Peek. Ody's own for a popup routed to another profile's Space, where Arc's wasn't seen: it stays here.
- **`show`**: Switches to the tab's Space and raises the window, as Arc does for a page asking to be shown and for another Space's tab picked in the command bar.
- **`spaceToShow`**: As Arc's `spaceToSwitchTo(whenSelecting:)`: a tab's own Space; a Favorite stays when the Space shares its profile, else goes to the first Space of its profile in the sidebar's order.

## Folders

- **`expandedFolderIDs`**: As Arc's per-window `expandedItems`: the folders expanded in this window.
- **`editingFolderID`**: Folder currently in inline rename (set when created inline so it focuses and scrolls into view).
- **`setAllFoldersExpanded`**: As seen in Arc: every folder of the shown Space, nested ones too.
- **`duplicateFolder`**: As Arc's folder Duplicate reads: nothing in the copy is opened, and nothing is registered for Undo.
- **`deleteFolder`**: As Arc: empty folders delete immediately; non-empty folders archive all descendant tabs in one undoable group and remove the folder once its tabs have closed.

## Favorites and pinned tabs

- **`showFirst`**: Ody's own, for the window a launch opens with none to restore: first unpinned, else first pinned. Any other new window starts with nothing selected, as Arc's.
- **`perform`**, at `if routesToLittleWindow(url, from: tabID) { return openLittleWindow(.int…`: As Arc's `navigateWindowContent`: an address given to a tab is judged as the tab's links are. A routed one opens where its route sends it, and one a pinned tab or Favorite turns away opens a tab.
- **`moveFavorite`**: As seen in Arc: a Favorite moved to another profile keeps its ID, last in that profile's grid. Its page closes and loads again there from its saved address, at once when shown, the window following, else once selected. Ody's own: the sheet names the profile, and the window follows to the profile's first Space.
- **`movedPinnedTabs`**: As seen in Arc: the Space's pinned tabs that left their saved address, shown or not, load it again.
- **`unfavorite`**: A tile dropped on the tab list, Ody's own way to Arc's command-bar Unfavorite Tab.
- **`favorite`**: Arc's `acceptAppTrayDrop`: a drop lands in the grid shown at the slot, a row joining it and a tile moving there, behind `maybeMove` when a drag paged to another profile's. As seen in Arc, dragged rows all become Favorites from the slot. Ody's own: in the sidebar's order.
- **`removeFavorite`**: Remove Favorite: archived under no Space once its page has closed, and nothing selected in its place, as Arc does.
- **`perform`**, at `if state.isFavorite(first) {`: A Favorite and a pinned tab are archived one at a time, by their own closes.
- **`archivePinned`**: A pinned row's ✕, which archives it as a Today row's does, as Arc's close button does.
- **`replacePinnedURLWithCurrent`**: As Arc's Replace Pinned URL with Current: the page's address, title and favicon become the tab's, with no reload.
- **`editPinnedURL`**: As Arc's Edit Pinned URL: the tab opens at the new address, its title waits for the page's, and a live page goes there at once.
- **`reconcile`**, at `if let tabID = reopenableTabID, state.tree.tab(tabID) == nil { reopenabl…`: As seen in Arc: a closed pin that is archived before the press comes back off the stack instead.

## Split View

- **`renamingItemID`**: The sidebar row asked to open its name field: a tab, or the split holding it.
- **`proposedSplitViewDropTarget`**: Arc's `interactionState.proposedWindowContentDropTarget`, while a tab is dragged over the page.
- **`emptySplitViewPaneIndex`**: As Arc's empty pane, which isn't stored: where Add Split View's command bar puts what it opens.
- **`emptySplitViewPaneOrientation`**: As Arc's `addPanel(…, orientation:)`: the toolbar's Add Top and Add Bottom Split stack a lone page with it.
- **`splitViewLayout`**: Arc's `SplitViewLayoutCache` entry for the window, as seen: its own pane sizes for the split it shows, given by a resize here; another window, and this one once it has shown something else, start from the stored ones.
- **`splitViewLength`**: The length the shown split's panes share, which its view reports.
- **`presentedTabIDs`**: As Arc's `SplitViewState.windowContentIDs`, its focused one the selected tab: the selected tab's split in pane order, or the tab alone.
- **`presentationChanged`**: As Arc's presentation updates, which its picture-in-picture rule answers: the pages that left the ones the window shows and those that joined them, so a pane that only lost the focus isn't named. The pane focused before comes first. A page's thumbnails are observed from the first time a window shows it, as Arc starts when its view loads.
- **`row`**: As seen in Arc: a split is one row, Switch to Split View. Its title here is its focused pane's, Ody's own.
- **`paneIndex`**: As seen in Arc: the bar over the sidebar's URL field opens a tab of its own and the empty pane goes unfilled.
- **`perform`**, at `guard let anchorID = selectedTabID, paneIndex != nil,`: As seen in Arc: Switch to Tab from the empty pane moves that tab into it. Ody's own: a split's row switches to it, where Arc's rule from the empty pane wasn't made out.
- **`perform`**, at `guard !isLittle, let anchorID = selectedTabID,`: Ody's own where the tab can't take a pane, as a full split: a new tab.
- **`openInSplitView`**: As Arc's Open in Split View: the tab joins the selected one on its right and takes the focus.
- **`openInSplitView`**: As seen in Arc: several tabs make one split in row order where the first was, the last one focused.
- **`combineAnchor`**: A row's tab, or the first of a split's.
- **`canCombineIntoSplitView`**: As seen in Arc: a full split still lights up under a held tab, and the drop does nothing.
- **`combineIntoSplitView`**: As seen in Arc: a tab dropped on a row's middle makes a split with that row's tab where it is, a pinned one's in the pinned section, or joins the row's split, before the row's tabs from its left half and after them from its right half; it takes the focus. Both tabs move as they are, with no copy left behind.
- **`combineIntoSplitView`**: As seen in Arc: dragged rows dropped on a row's middle make one split with it, and the leftmost pane is shown. The rows go on the side of the row's half they are held on, LIKELY as a single tab's: Arc's were only seen from the left half, before the row. Ody's own: the rows in the sidebar's order, where Arc reverses them, and those past four panes stay rows, where Arc leaves out one it picks.
- **`editSplitView`**: As seen in Arc: a lone pinned tab or Favorite among `tabIDs` goes into the split as its own item and page, and a copy keeps its place, its page loaded at once at the address the page was at.
- **`duplicateSplitView`**: As seen in Arc: the copy isn't selected, and its pages load at once in the background.
- **`moveItem`**: As seen in Arc: Move to ▸ takes a tab, a split or a folder whole to that Space, a pinned one staying pinned. A shown one takes the window to that Space with it; one that isn't leaves the window where it is and its page running. A Space of another profile asks first, and as a page can't change profile, the item's pages close and load again in that profile, at once when the window follows and once selected otherwise, with nothing of the old profile's.
- **`separateFromSplitView`**: As seen in Arc: the tab is selected, alone, right after the split it left.
- **`separateAllSplitViewChildren`**: As seen in Arc: the focused tab stays selected.
- **`splitViewLayoutOrientation`**: The shown split's, or the one a drop on a lone page proposes.
- **`acceptSplitViewDrop`**: Arc's `handleSidebarItemDroppedOnSplitView`, as seen: at an edge the tab becomes a pane there, in a split made with the lone page in the edge's orientation; on a pane of a split it replaces that pane's tab; on a lone page it is only selected. The tab takes the focus. A tab the window already shows gets `addPanel` instead, as seen: the tab is in the slot it was dropped on and the empty pane where it was. As seen in Arc, a Favorite's drop there does nothing.
- **`acceptSplitViewDrop`**, at `guard !state.isFavorite(tabID), state.space(containing: tabID)?.id != sp…`: Ody's own: a tab of another Space moves to the top of this one's list and is shown here, as the card over the page says. Arc's goes back to its own Space and the window with it, moving nothing.
- **`arrives`**: As seen in Arc: a tab of another Space leaves it for the split here.
- **`addSplitViewPane`**: Arc's `addPanel`: an empty pane, the last one unless a pane's menu placed it, and the command bar to fill it.
- **`switchToSplitViewPane`**: Arc's `switchToSplitViewPane(at:)`.
- **`switchToAdjacentSplitViewPane`**: Arc's `switchToAdjacentSplitViewPane(offset:)`, with wraparound.
- **`flipSplitViewLayoutOrientation`**: As seen in Arc: every pane turns, and the factors stay.
- **`paneShares`**: The window's own shares for the split it shows, else the stored ones.
- **`resizeSplitViewPanes`**: As Arc's `handleSplitViewPanesResized`: the window keeps the layout, and the split's factors take it once the resize ends.
- **`expandFocusedSplitViewPane`**: As seen in Arc: the focused pane takes all the width the others' least leaves it, and a second time changes nothing.
- **`cards`**: As Arc's filter, which keeps the items that are their own selectable root: a split is one card, here the pane this window focuses in it.
- **`addPeekToSplitView`**: Arc's `addModalToSplit`: the Peek's page becomes a tab on the right of the one it was opened from, focused.
- **`home`**: A split the move left with one tab is gone, so a pane's place is read through where the split was.
- **`clearsAllTabs`**: Arc's `clearTabAction`: Clear keeps the window's selected row only when it is one of several in Today, a split counting as one.
- **`deselectSplitView`**: As seen in Arc: ⌘W on a Favorite split leaves nothing selected, its pages hidden, not unloaded.
- **`closeSplitViewPages`**: As seen in Arc: ⌘W and the "—" of a pinned split unload all its pages and leave nothing selected, and the split stays pinned.
- **`closeSplitView`**: As seen in Arc: a split's ✕ archives its tabs in one step, "Archive Tabs" to undo.
- **`reconcile`**, at `if let layout = splitViewLayout,`: Arc's `restorableSplitViewLayout` is for the panes it was made with.
- **`panes`**: As seen in Arc: closing a pane focuses the next one, or the one before the last.
- **`case`**: As Arc's placement for a request ADK made a split view, with ⌥ held: a new page beside this one. Ody's own in a Little window, as its ⌘-click there: the page it shows goes there.
- **`held`**: As Arc's policy for a background page, with ⌘⌥ answered before the engine made it (`backgroundPagePolicy`): with ⌥ among the keys held, as an ⌥-clicked link, a split.
- **`full`**: As seen in Arc: the link's page on the right of the one it came from, focused, a pinned tab or Favorite going in as itself. Ody's own where that one can't take a pane: a tab. As seen in Arc: at its four panes a split takes no more, and the page opens behind it, after a toast.
- **`routedSplitSpace`**: As seen in Arc: a split a pinned tab or Favorite asks for, with a link its rules turn away, is made where a route sends the link, and the window goes there. Ody's own for a route to another profile's Space, where Arc's split keeps running the opener's pages: the split stays here, as a tab's page belongs to its Space's profile.

## Peek

- **`peeks`**: Pages shown over the window as Arc's Peek: by the tab they were opened from, whose state they are, or by the Archive entry they show.
- **`peekAwaitingDismissal`**: Arc's `awaitingDismissConfirmation`: the Peek whose Escape asks for a second one, and the wait for it.
- **`departingPeekTargets`**: Tabs kept peeked under collapsed folders for 100 ms after selection leaves them, as Arc's `reparentPeekingIfNecessary(for:requiresDelay:)`.
- **`address`**: What the address field shows: the live page's URL, else the tab's saved one while its page is pending. As Arc: a Peek's while one is up.
- **`siteSettings`**: As Arc's Site Controls: read when it opens and after each change, for the site of the page in front, a Peek's while one is up, in its tab's profile; only a secure page lists its settings. Automatic picture-in-picture is always among them and allowed unless blocked, Chrome's Ask included.
- **`scheduleDepartingPeek`**: As Arc's `reparentPeekingIfNecessary(for:requiresDelay:)`: leaving a tab inside a collapsed folder keeps it peeked for 100 ms before the collapsed folder closes over it.
- **`makeTab`**: As Arc's `createTab`: the opener's group gains the tab, a tab with no opener starts one with the tab shown, and a Peek's page starts one with the Peek's owner.
- **`peekArchived`**: As Arc: no history, and the entry stays.
- **`expandArchivePeek`**: As seen in Arc: into the shown Space, not through Air Traffic Control.
- **`expandArchivePeek`**, at `if let spaceID = state.space(containing: entryID)?.id {`: Another window brought the entry back; selecting its tab is Ody's own, after Arc's ⇧⌘T.
- **`closePeek`**: Closes as the user would, so a `beforeunload` handler can keep the Peek, as Arc does. The page is asked once its card is back at its source, Ody's own order: when Arc's dismissal asks the page wasn't traced.
- **`closePeekAtOnce`**: For a card that is already out of sight, as after a swipe.
- **`escapeKeyPressed`**: As Arc's `onEscapeKeyPressed`, for an Escape a page reported: a load in front stops first, and the Peek closes, or asks for a second Escape where the page took the key or has a text field active, unless the `exit` binding says otherwise. Arc also closes its translation bubble first, which Ody has none of. The load is the front page's, where Arc's is its current content's, untraced for a Peek.
- **`reopenPeek`**: As Arc: the Peek's tab is selected and the Peek returns over it with its history, its Archive entry gone. Nothing shows when the tab already has a Peek, or when the tab is gone, which also keeps the entry.
- **`archivePeeks`**: As Arc: closing the window or quitting archives each Peek's page.
- **`archivePeek`**: As Arc's `beginCloseWindowContent`, which archives nothing of an incognito window: its Peek leaves no entry. `saving` is for a caller outside an edit and a reconcile, where the entry needs its own save.
- **`closeArchivePeek`**: The page stays in `peeks`, unshown, until it reports closed.
- **`adopt`**: The tab's Peek comes along, as Arc's does. Ody's own, where Arc drops `takeOwnership`'s status: a page the engine didn't move stays with its holder, and so does its Peek.
- **`peekEnded`**: A Peek the user closed leaves an entry under its tab's Space, as Arc does; one that closed itself, or showed an Archive entry, leaves none.
- **`isInSight`**: As Arc's `visibleWindowContentIDs`: the pages the window shows, its Peek's included.
- **`inWindow`**: As seen in Arc, in any window: a Shift-click inside a Peek opens no second Peek but a window. A Little window has no Peek, as Arc's: its Shift-click is a window too.
- **`peek`**: Ody's own: a new Peek replaces the tab's current one, archived at once.
- **`peek`**, at `page.startObservingThumbnails()`: As Arc, whose card for a tab left with a Peek on it has the Peek's picture from its page's load.
- **`presentPeek`**: A Peek made out of sight, behind another tab, is open when its tab is shown.

## Little Ody

- **`style`**: Arc's `WindowStyle`; a Little window's carries its state.
- **`littleMoveButtonFrame`**: Where a Little window's Open in button is, for the list that opens over it.
- **`openLittleWindow`**: As Arc's `createOrFocusLittleBrowserWindow`, on the profile given or the last used one.
- **`littleDestination`**: The Space a Little window of the profile would move its page to.
- **`isLittleIdle`**: As Arc's sweep reads a Little window: every page was last active before `date`, and none plays or records.
- **`subscribeToLittleDownloads`**: As Arc's `setupSubscriptions`: a Little window hears of every download of its profile from then on, whichever window starts it, and of none of an incognito context. As seen in Arc, a profile switch doesn't move it: the tray goes on with the profile the window was made in.
- **`reusesLittleWindow`**: As Arc's reuse of a Little window: it was opened on this very address, shows a page of its host, and that page can't go back, by its history or to the page that opened it.
- **`openLittleLink`**: As Arc's, on a match: a new page in front, opened from the one shown.
- **`lost`**: As seen in Arc: a page a profile switch left in the Little window's old profile doesn't outlive the window in a Space of its new one.
- **`moveItems`**, at `if !standalone {`: As Arc's `completeMoveItems` reads. Ody's own: not from a Blank or Little window, whose items leave it.
- **`setLittleProfile`**: As Arc's `changeProfileInLittleBrowser`: the window's own profile changes, and its hidden Space's with it, as seen in Arc's file. The shown page is made again in the profile on its tab, and the others go on in the profile and Browser they have. A window opened on a link teaches the link's host its profile.
- **`archiveLittlePages`**: As seen in Arc: the window closes at once, a page at a time into the Archive, with no stack and no toast.
- **`littlePageMoved`**: As seen in Arc: a Little window whose page moved out closes, its other pages into the Archive, and after them a moved page that is lost with it, from the Space it reached.
- **`littleLinkPolicy`**: As seen in Arc, for a link in a Little window's page: no route takes it out of the window. One routed to Little Arc opens another Little window, whose page the engine makes in a browser of its own, and one routed to a Space a new page in front here.

## Command bar

- **`autocompletes`**: By profile: ArcCore keeps one omnibox per window.
- **`openCommandBar`**: As Arc: ⌘L edits the front page, the Peek included, and does nothing over a dialog; with no tab selected it makes one as ⌘T does. As Arc's `handleCommandBarPlaceholderClick`: from the sidebar's URL field the bar opens over that field.
- **`closeCommandBar`**: As seen in Arc: a Little window that is its bar alone goes with it.
- **`updateCommandBarForSelection`**, at `guard opened.tabID == nil, selectedTabID == nil, let profileID = shownPr…`: As seen in Arc: the open bar follows a swipe between Spaces with no selected tab.
- **`commandBarCurrentPage`**: As Arc's `WindowData.currentItem`, ⌘L's first row with nothing typed. Ody's own: over a Peek it is the Peek's page, whose address ⌘L edits.
- **`commandBarTabs`**: As Arc's command bar: the profile's Favorites and the tabs of all its Spaces but the selected tab, each with an address.
- **`commandBarTabs`**, at `guard let space, !isLittle else { return [] }`: As seen in Arc: a Little window's bar offers no tab.

## Library, downloads and archive

- **`librarySections`**: As seen in Arc: an incognito window's Library has only Media, Downloads and Easels, of which Ody has Media and Downloads.
- **`archiveTabs`**: As seen in Arc: ⌘W or Archive Tabs takes every tab at once, pins too, in one step, and ⇧⌘T brings the selected tab back first, then the rest from the bottom.
- **`restoreArchived`**: As Arc's `unarchiveAndPutBackItem`: a route to another Space than the shown one wins; else back to the Space it came from, else the shown one. The Default doesn't apply, and the tab isn't selected but loads at once, a fresh page of the saved URL, even in a hidden Space.
- **`restoreArchived`**, at `if let profileID = state.profile(containing: id)?.id, profileID != state…`: Ody's own, as Arc's wasn't seen: a page can't change profile, so a tab an undone Delete Space brought back drops its page, and its split's, when the restore takes it into a Space of another profile, and loads again there.
- **`archiveTabs`**: As Arc's: the unpinned tabs below this one, the selected one included; ⇧⌘T brings them back from the top.
- **`archiveTabs`**: As Arc's `archiveItemsAbove`: the unpinned tabs above this one, which stays and is shown in place of the selected one when that goes.
- **`archiveOtherTabs`**: As Arc's `archiveUnpinnedTabs(in:excluding:)`: the Space's unpinned tabs but these, as Clear does; pinned tabs and Favorites stay, and so does the multi-selection.
- **`archive`**: A close the user asked for goes on the stack of the window they asked in, as Arc's does. The session ID goes with it, Ody's own: Arc keeps it in the window that held the page, so a close from another window comes back with a fresh load there.
- **`archive`**, at `if sidebarContext == .incognito {`: As seen in Arc: an incognito tab closes without an Archive entry, and ⇧⌘T still brings it back.
- **`archive`**, at `if let closed, requester?.isLittle != true {`: As Arc's: a Little window has no stack of closed pages.

## Closing, undo and restore

- **`afterClose`**: Run by the window's controller once the window has closed.
- **`reopenableTabID`**: Arc's `reopenableItemID`: the pinned tab or Favorite whose close left this window's selection, until the next selection. ⇧⌘T selects it again before it takes anything off the stack.
- **`askingToClose`**: From the eject before the window asks its pages until it closes or a page keeps it.
- **`closedGroups`**: As Arc's `ClosedSidebarItemsCache`: what the user closed from this window, a group for each close with a step for each tab, the last ten, in memory and gone with the window.
- **`promptedPermissionRequest`**: What the prompt draws: the answered request stays until its popover has closed.
- **`restore`**: As Arc: a restored window comes back on its Space and doesn't build its contents itself: they come with the engine's restored pages. As seen in Arc, the tab it showed is selected from its first frame, over the page's card, when the last session had a page for it. Its dates come back too, as Ody's own: Arc saves them with the window, and what its restore does with them is unknown.
- **`receive`**: As Arc's `restoreTab`: each restored page takes the sidebar item that had its tab in the last session, and one with no item, or whose item has a page, goes. Ody's own: with no page for the tab the window showed, the window is as Arc's with its switch off.
- **`show`**: As Arc's selection after a close, an ordinary one: recorded and stamped. Arc's close clears a closed item as the previous one; a deselected item stays it.
- **`moveItems`**, at `if isLittle {`: As seen in Arc: Open in closes the DevTools window of the page it moves.
- **`snapshot`**: Nothing for a tab without a page, as Arc's card for an unloaded tab is blank.
- **`close`**: The Peek is given, as the selection can move on while its card collapses.
- **`restoreLastClosed`**: As Arc's `reopenLastClosedTab`: the newest step of this window's newest close. A tab that is open again is selected; one that is gone returns where it was with its history. Restore and the Archive Peek load fresh.
- **`restoreLastClosed`**, at `if group.steps.isEmpty {`: As Arc's `removeUndos` after the last step: ⌘Z has nothing left of this close to bring back.
- **`reopen`**: Steps back where they were, a split closed whole as one. The selected tab comes with its history; the others are rows without a page.
- **`perform`**: As Arc replays what its undo manager sends back. An undone close returns whole, the tab the window was showing shown again; a group that ⇧⌘T emptied or that fell off the ten kept brings nothing, as Arc's. The redone close leaves nothing selected in its place, as Arc's does.
- **`group`**: Ody's own: on the stack before its pages have closed, so the step is filed while the redo runs and the other redos stay. Arc files it when they have, and a redone close of a loaded tab leaves a second step that does nothing.
- **`close`**: ⌘W. An unpinned tab's page, wherever it lives, is closed as the user would and the tab archived once it is gone, so a `beforeunload` handler can keep both, as Arc does; a pinned one keeps its entry and drops its page; a Favorite is only deselected, its page reloading the saved URL in the background when it has left it, as Arc does.
- **`closeModalItemSwitcherItem`**: The switcher's W. As seen in Arc, a pinned tab or Favorite is not closed as ⌘W closes it: whether or not the window shows it, it is deselected and its page dropped, nothing takes its place and ⇧⌘T has nothing to select again, and its card keeps its picture. A window that shows it too keeps it selected and has its page. Ody's own: a pane of a split closes as ⌘W, what Arc does with one wasn't traced.
- **`closeTogether`**: One close of several tabs from this window, one entry on its stack, the steps going back from the last.
- **`closeTogether`**, at `if window?.undoManager?.isRedoing == true { push(group) }`: AppKit needs the inverse during redo, even when live pages report their closes later.
- **`permissionPromptClosed`**: As Arc: the prompt's close dismisses the request its page holds by then, so one queued behind an answered request is never shown (arc-permissions.md §11 L7).
- **`ejectPagesForClose`**: As Arc's `tryToEjectWindowContentsForClosing`, before the window asks: a closing global window hands each page to the global window whose placeholder for its tab is the newest, else to the first one. A page with no window to go to, or that the engine didn't move, stays to be asked. Ody's own, where Arc's weren't seen: the order of windows without a placeholder, and a page still being made stays. A window with a sidebar of its own neither gives nor takes: as seen in Arc, its pages end with it, a Peek's with no Archive entry.
- **`cancelClose`**: As Arc's cancelled close: pages that left stay where they went.
- **`dropAll`**: What the eject left ends with the window: pages that were asked, or still being made, and Peeks.
- **`dropAll`**, at `if !askingToClose { ejectPagesForClose() }`: A window closed without being asked.
- **`end`**, at `window.createdDates[tabID] = nil`: As Arc's close: a pinned tab keeps when a window last showed it, not when one made it.
- **`closesWindow`**: As seen in Arc: a Blank Window's last tab goes unarchived, and the window closes with it; a Little window's last page is archived as its others are, and the window closes too.
- **`end`**, at `if wasSelected, let referrer, referrer != next { show(referrer) }`: Ody's own: a referrer in another Space is shown there. What Arc's close does with it wasn't traced.
- **`push`**: As Arc's close: the group goes on the window's ten and its undo step, under the group's ID, on the window's undo manager. A group that falls off the ten leaves its step behind, as Arc's does.
- **`handOff`**: As Arc's eject on deselection, a page still being made goes too.
- **`closeCancelled`**: A refused auto-archive counts as a view, so the next sweep doesn't ask again.
