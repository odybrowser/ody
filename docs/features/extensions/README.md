# Extensions

Ody implementation notes. The [Chromium chapter](../../architecture/chromium/README.md)
shows where the stores, window owners and native views fit together.

Chrome extensions install from the Chrome Web Store and run in Ody as they do
in Arc: Chromium's extension system is untouched, and the app draws the parts
Chrome would draw with its own views. Core gives each window's `Browser` an
extensions container of its own, as ArcCore does, and patch 0010 leaves
Chrome's install and uninstall dialogs out of the build, so Core defines the
two functions that make them. ArcCore replaces both too.

## Installing and removing

The store's own button starts the install. As Arc's internal extension does,
Core's renderer hides Chrome promotion dialogs and the "Switch to Chrome"
banner on `chromewebstore.google.com` and replaces "Chrome" with "Ody" in the
store's action buttons. Chrome then asks before it goes on,
and the question reaches the app through the page that asked: a panel 450 pt
wide over the window, dimmed with the grey Arc's sheets and dialogs share, with
Ody's icon, the extension's, "Add the “‹name›” extension to Ody?" and Chrome's
permission warnings under "It can:", or "This extension requires no special
permissions." Return adds the extension and Esc cancels. Nothing is shown once
the install ends, as in Arc.
A new install is pinned, which is Chromium's own doing in this version.

Removing asks the same way, "Remove “‹name›” extension from Ody?", whichever
path started it: the extension's menu, the store's button or Chrome's
extensions page. A request the app lets go of unanswered, as when its page
closes, is declined.

The panel is drawn in the window, as Ody's other dialogs are; Arc uses a child
window. It stays with its page while another tab is shown. Chrome's prompts to
re-enable an extension or grant it more permissions are declined for now.

## Where extensions show

- **Extensions menu.** The profile's extensions by name, each running its
  action; a disabled blank item when there are none, as Arc has; then Add
  Extension…, which opens the store's extensions page in a new tab, and Manage
  Extensions…, which opens `chrome://extensions`.
- **Site Controls.** An Extensions section as Arc's: 48×32 tiles four to a
  row, then "+" for the store. A click runs the action. A pinned extension
  carries a pin badge on its tile's corner; one that isn't shows a pale badge
  only while its tile is under the pointer, and a click on either toggles the
  pin. While the pointer is over the section, "Manage" shows at the end of its
  header line and opens `chrome://extensions`. The "…" menu has Manage
  Extensions… and Add Extension… too.
- **Sidebar URL pill and tray (Toolbar hidden).** Pinned extensions sit at the
  end of the sidebar URL field, left of Copy Link and Site Controls, while all
  of them fit beside a 100 pt host (up to three at the default 241 pt sidebar
  width), fading in with the field's hover controls. When more are pinned than
  fit and the Space has Favorites, they move together into an always-visible
  28 pt tile row directly above Favorites; without Favorites, the URL field
  keeps as many trailing pins as fit (at least one).
- **Top toolbar (View ▸ Show Toolbar).** Pinned extensions appear left of Site
  Controls, showing as many trailing pins as fit in the space beside the
  centred URL at 36 pt per slot.
- **The extension's menu.** A right-click on a tile or pinned button shows
  Chrome's own menu for the action as a native menu, with Arc's wording and
  order for the removal and the pin: Remove from Ody, then Pin or Unpin.

## Popups

An action's popup page opens in a titled window with no title, 50 pt in from
the browser window's right edge and 10 pt below its top, sized by the page
within Chrome's limits (25×25 to 800×600), and closes when it stops being the
key window, as Arc's does. Core keeps the popup's host where Chrome would
build its bubble and hands the app the page's view and size. One popup shows
at a time.

## Pages an extension opens

A tab Chromium puts in a window itself, as `chrome.tabs.create`, a link in a
popup and the menu's Manage Extension do, becomes a tab at the top of the
Space, selected when Chromium made it the active one. Arc adopts these the
same way; where it puts them is unknown, so the place is Ody's own.

## Layers

| Layer | Holds |
| --- | --- |
| UI | The Extensions menu, the Site Controls section, the consent panel and the popup window |
| ODK | `Extensions` per profile, `Browser` per window and profile (toolbar actions, popup, engine-opened pages) and the page's extension request |
| Core | An observer of the profile's extension registry, the extensions container with the popup host and Chrome's menu, and the bridge from Chrome's two dialogs to the page |
| Chromium | Patch 0010 |

The stub engine has a small catalog: its pages have an "Add an extension"
link, and its actions open a placeholder popup that can grow, open a tab and
close itself.

Not done yet: side panels, tab groups, omnibox keywords, extension commands and
their shortcuts, windows an extension creates, the re-enable and permissions
prompts, install errors and unpacked extensions.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Extension views and native code

From `AddressControls.swift`, which is gone. Its members are in `Features/Extensions/macOS/PinnedExtensionButton.swift`, `Features/Navigation/macOS/ToolbarAddressLabel.swift`, `Features/Navigation/macOS/SiteControlsButton.swift`, `Features/Extensions/macOS/ExtensionPickerHost.swift`.

- **`SiteControlsButton`**: Arc's Site Controls button, which its permission prompt hangs from too, on websites and Arc's own pages. Ody's own: disabled on other pages, which Arc's research didn't cover.
- **`SiteControlsButton.hostsPermissionPrompt`**: One button of the window hangs the permission prompt: Arc's split has two, and its prompt goes with the first one to close. In a split that one is the sidebar field's button while the field is shown, and the focused pane's Site Controls button while Show Toolbar hides the field. Arc's split was seen with the toolbar off only, so the second case is Ody's own.
- **`SiteControlsButton.page`**: As Arc: the page whose address sits beside it, a Peek's while one is up.
- **`SiteControlsButton.body`**, at `.onChange(of: [page?.id.uuidString, page?.url?.host()]) { showingSiteControls = fals …`: As Arc: another tab or another site closes it, a navigation within the site doesn't. Where Arc draws the site's edge is unknown; the host is Ody's own.
- **`ExtensionPickerHost`**: Arc's `extensionPickerMonitor`, on the Site Controls button that shows the picker.
- **`ExtensionPickerHost.inToolbar`**: Ody's own, Arc's wasn't seen without its toolbar: the sidebar's button takes the picker only when no toolbar's does.
- **`ExtensionPickerHost.host`**, at `if !NSEvent.modifierFlags.contains(.command) { select() }`: ⌘ can be up before the monitor is.
- **`ExtensionPickerHost.handle`**: As Arc's: ⌘ let go or Return picks, E and the arrows move.
- **`ExtensionPickerHost.handle`**, at `default: break`: Arc sends a cancel here, yet seen live Escape and other keys change nothing.
- **`CopyLinkButton`**: Arc's Copy Current URL button.
- **`PinnedExtensionLayout`**: Where Arc places pinned extensions when the top toolbar is hidden (`WindowState+CommandBarPlaceholder` and `WindowState+AppTray`): inside the URL pill while all of them fit beside a 100 pt host, else moved together into a row above Favorites; without Favorites, the URL pill keeps as many trailing pins as fit (at least one).
- **`PinnedExtensionLayout.fitsInAddressField`**: 28 pt per button + 1 pt gap + 100 pt host room + 20 pt field insets + 16 pt sidebar padding.
- **`ExtensionActionIcon`**: The engine supplies the icon with the extension's badge already drawn.
- **`PinnedExtensionButton`**: A pinned extension button for the sidebar URL pill or top toolbar: left-click runs the action, secondary click opens Chrome's native extension menu.
- **`SecondaryClick`**: Takes the secondary click over a view and nothing else; the engine draws the menu, which SwiftUI's own can't.
- **`ToolbarAddressLabel.hostText`**: Arc gives the host more weight and the rest five sixths of its opacity.
- **`ToolbarAddressLabel.scheme`**: Arc omits HTTPS and shows the HTTP scheme on local pages.
- **`WindowModel.addressLabel`**: As Arc's field: the host without a leading `www.`, and nothing else. Ody's own: the whole address of a page without a host.
- **`WindowModel.addressLabel`**: What the field shows on a Space's page: its selected tab's, the window's Space's with its Peek.
- **`WindowModel.addressLabel`**: `whole`, as seen on a stacked split's panes: the address after its scheme.

From `ExtensionPopupWindow.swift`, now `Features/Extensions/macOS/ExtensionPopupWindow.swift`.

- **`ExtensionPopupWindow`**: Arc's extension popup as measured (arc-extensions.md §8b): a titled window with no title, 50 pt in from the browser window's right edge and 10 pt below its top whichever button opened it, sized to the popup's page, closed when it stops being the key window. The page fills the content area under a standard title bar, which leaves the window 4 pt shorter than Arc's for the same page.

From `ExtensionRequestView.swift`, now `Features/Extensions/macOS/ExtensionRequestView.swift`.

- **`ExtensionRequestView`**: Arc's consent panels as measured (arc-extensions.md §8b): 450 pt wide, centred over the dimmed window; Ody's icon with the extension's and what it can do for an install, a puzzle piece for a removal; Return accepts, Esc cancels. Drawn in the window as Ody's dialogs are, where Arc uses a child window.
- **`ExtensionRequestView.body`**, at `panel`: As Arc's Dialogs sheet, which its install prompt is.
- **`PanelButton`**: Arc's panel button: its title, then the key that presses it.

From `core/browser/ui/extension_dialogs_impl.h` and `extension_dialogs_impl.mm`, where these stood as comments. The files keep their licence notice, the namespace closers that clang-format writes and the include guard.

- **`ExtensionInstallPrompt::GetDefaultShowDialogCallback`** and **`ExtensionUninstallDialog::Create`**: Core's definitions, in `extension_dialogs_impl.mm`. They make Chrome ask the app, through the page, before it installs or removes an extension, as ArcCore's replacements for Chrome's two dialogs do.
- **`DisableExtensionInstallUI`** (was `InstallExtensionDialogs`): Keeps Chrome from showing anything once an install ends, as Arc. Chrome's bubble and its error dialog are views anchored to its toolbar; this is the switch its tests use, which needs no patch. Called before the browser starts.
- **`MakeReply`**: Chrome's flows wait for an answer, so one always comes: the app's, or a decline when the app drops the request unanswered, as a closed page does.
- **`FindPage`**: As ArcCore's prompt: the page that asked, or the active page of the Browser the parent window has for the profile.
- **`ShowInstallDialog`**, at `prompt->type() != extensions::InstallPromptData::INSTALL_PROMPT`: Re-enable and permission prompts are declined until they have dialogs.
- **`UninstallDialog::Finish`**: Deletes this: the dialog's owner drops it once it has closed.

`Features/Extensions/macOS/ExtensionsMenu.swift` keeps these members.

- **`ExtensionsMenu`**: Arc's Extensions menu (arc-extensions.md §8, §8b): the profile's extensions by name, each running its action, a disabled blank item in their place when there are none, then Add Extension… and Manage Extensions….
- **`ExtensionsMenu.menuNeedsUpdate`**: The items go to the front browser window whatever window is key, as an extension's popup is.

Return to the [feature inventory](../README.md).
