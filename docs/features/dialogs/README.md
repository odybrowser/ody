# Dialogs and permission prompts

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A page's JavaScript dialog, its permission request and an extension's install
or removal question belong to the page that asked. The window that shows the
page shows them, as in Arc.

## Where it lives

- `Features/Dialogs/` holds `PageRequests`, a table keyed by page,
  `PermissionPrompt`, which decides the request a window prompts for, and
  `ReloadPrompt`, the words and the undo a feature gives a reload it starts.
- `Features/Dialogs/macOS/` holds `PageRequestCenter`, the application's
  three tables, `SavePrompts` for a window's save-password and save-card
  prompts, and the views: `DialogView`, `PermissionRequestView`,
  `PermissionPromptPopover`, `DialogSheet` and `TextInputDialog`.
- A request is answered through its table, once. A page that moves to another
  window keeps its requests. A page that closes drops them unanswered. The
  live engine dismisses a JavaScript dialog itself when its page leaves a
  window, so there a moved page arrives with its permission request and no
  dialog.
- `PageRequestCenter.reload` reloads a page for a feature. If the page then
  asks before unloading, that dialog shows the feature's `ReloadPrompt`:
  its title, message and confirming button, and Cancel runs its undo before
  the engine is answered. The prompt belongs to that one reload.
  `PageLoadEnd` drops it when the page stops loading, and a closed page drops
  it too. The [ad blocker](../ad-blocker/README.md) uses it for its site
  toggle, as Dia does.

## Page confirmations

Chromium asks a few things in an infobar, a strip Chrome draws under its
toolbar and Ody never had. Core passes on the ones that are questions, and
`PageNotices` shows the front page's first one as a banner at the top of the
page, above the toast slot. The
[engine parity record](../../decisions/engine-parity/README.md#infobars) has
the three kinds, the rules and what is still dropped.

- `ODK.PageConfirmation` is the request: Chromium's message, its button
  labels and one `respond` that works once. `Page.confirmations` lists a
  page's, and the list changing is a state change of the page.
- `ConfirmationBanner` draws the message as selectable text, a button for
  each label Chromium gave and a close box that dismisses. It names its
  kind to accessibility ("Extension debugging", "Extension connection
  request", "Developer tools folder access") and adds no words to the
  request itself.
- The banner belongs to the page, not the window. It shows over whichever
  window presents the page, goes when the page leaves the front and comes
  back with it. It is not modal: the page under it stays usable, as under
  Chrome's infobar.
- The look is Ody's own. Arc forwards these to its app and how it draws them
  is not recorded.

`PageNotices` also raises the blocked pop-up toast, in the
[navigation note](../navigation/README.md#blocked-pop-ups).

### What was checked and what was not

| Kind | What it covers | State |
| --- | --- | --- |
| Engine state | A confirmation appears in `Page.confirmations` with Chromium's words, each of the three answers reaches Chromium's delegate once, and the entry ends with its infobar | Run on the live engine for two of the three kinds, in the engine parity record |
| Stub | The same list, from the stub page's "Ask a confirmation" button | Run through the model. The stub has no debugging port, so nothing drove its page |
| Native | The banner as drawn and as pressed | **Not verified.** The verification allowed reaches pages only, on both engines, in that phase and again on 2026-12-28 |

By hand, on the stub with any page's "Ask a confirmation" button, and on
the live engine with an extension that calls `chrome.debugger.attach` on the
tab:

1. Raise the confirmation. A banner appears at the top of the page with
   Chromium's sentence, which can be selected, a button for each choice and
   a close box. The page under it scrolls and takes clicks.
2. With VoiceOver on, the banner names its kind, as "Extension debugging".
3. Select another tab. The banner goes. Come back: it is there again. On the
   live engine the debugger's banner is on every tab of the window, as
   Chromium shows that infobar on each.
4. Show the page in a second window. The banner is over the window that
   presents the page and not the other.
5. Press a button. The banner goes and does not return. On the live engine
   "Cancel" detaches the debugger: the extension's `chrome.debugger.onDetach`
   fires with `canceled_by_user`.
6. Raise it again and press the close box. The same, as dismissing detaches.
7. Raise it again on the stub and close the tab. The banner goes with the
   page and nothing is answered.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Dialog views and native code

From `Dialogs/DialogButtonView.swift`, now `Features/Dialogs/macOS/DialogButtonView.swift`.

- **`DialogButtonView`**: Arc's `Dialogs.DialogButtonView` with its key hint: "ESC" on cancel, the return symbol on the primary button. The auxiliary button is the cancel button with no key.
- **`DialogButtonView.fill`**: Arc's disabled buttons keep their hue: a pale fill, and on the primary one text in its own tint.
- **`DialogText`**: The dialogs' text as Arc sets it: a 17 pt bold title over 14 pt body text.
- **`DialogTextField`**: The dialogs' one-line field in a rounded box.
- **`DialogIcon`**: Where Arc's dialogs show their mascot, 62 pt square. The symbols are Ody's own: the art is Arc's.

From `Dialogs/DialogSheet.swift`, now `Features/Dialogs/macOS/DialogSheet.swift`.

- **`DialogSheet`**: Arc's dialogs: a sheet on a window, drawn by the dialog's own view. Escape and Return reach the cancel and primary buttons.
- **`DialogColor`**: Arc's dialog colours as measured in light; the dark ones are Ody's own, Arc's dark dialogs weren't captured.
- **`DialogColor.sheet`**: Arc's `PopoverBackground`: dark as its asset catalog has it.
- **`DialogColor.picker`**: Arc's `ProfilePicker` chip: measured in light, and in dark the values of its asset catalog.

From `DialogView.swift`, now `Features/Dialogs/macOS/DialogView.swift`.

- **`DialogView`**: Arc's dialog as measured: a 260 pt panel centred on the window, 448 for long text, over a scrim that covers the sidebar too; Chrome's title line, message and buttons. Enter accepts, Esc cancels and does nothing to an alert.
- **`DialogView.scrim`**: As measured in Arc behind its dialogs and its Dialogs sheets: a flat grey by the window's appearance, the system's dim for a sheet.
- **`DialogView.shape`**: As measured in Arc: the panel in the system's sheet glass with no shadow.
- **`KeyTrap`**: Takes the keyboard from the engine's view, which would otherwise swallow Enter and Esc while its renderer waits on the dialog.

From `PermissionRequestView.swift`, now `Features/Dialogs/macOS/PermissionRequestView.swift`.

- **`PermissionRequestView`**: Arc's permission prompt as seen live: a popover 262 pt wide with the first kind's badge, the question and two buttons, "Not Now" storing Block and "Allow" granting for good. A click outside or leaving the app dismisses it; Esc does nothing.
- **`PermissionRequestView.question`**: `site` is "this website" on a Little window's card, as seen in Arc.
- **`WindowModel.permissionPromptBinding`**: For a popover on the page's own bar; a click outside or leaving the app sets it false, which dismisses. As Arc: a Peek's hangs from its toolbar, and from the sidebar's URL field while the toolbar is hidden.
- **`PermissionKind.promptName`**: As Arc's prompt words them: seen live for location, clipboard, camera and microphone; the rest follow the comments on Arc's strings.

From `Dialogs/SaveDialog.swift`, now `Features/Dialogs/macOS/SaveDialog.swift`.

- **`SaveDialog`**: The layout Arc's save sheets share: an icon tile, a title, a line under it, and Save beside a cancel. The colours are Arc's in dark; in light the icon tile is Ody's own, Arc's light sheets weren't captured.

From `Dialogs/SavePasswordDialog.swift`, now `Features/Dialogs/macOS/SavePasswordDialog.swift`.

- **`SavePasswordDialog`**: Arc's save password sheet: its three buttons are the engine request's three answers.

From `Dialogs/TextInputDialog.swift`, now `Features/Dialogs/macOS/TextInputDialog.swift`.

- **`TextInputDialog`**: Arc's `TextInputDialogContext`: an optional icon, a title, an optional line under it, one field with its text all selected, and Cancel and the confirming button.

From `WebDialogFeature/WebDialogWindowController.swift`, now `Features/Dialogs/macOS/WebDialogWindowController.swift`.

- **`WebDialogWindowController`**: As Arc's `WebDialogFeature.WebDialogWindowController`: the engine's dialog in a window of its own, begun as a sheet on the page's window at the dialog's size.
- **`WebDialogWindowController.init`**, at `windowFrameAutosaveName = "webDialogWindowAutosaveFrame"`: As Arc's: the frame is saved under this name, and each showing takes the dialog's size again.

### Core's prompt and dialog definitions

From `core/browser/ui/permission_prompt_impl.h`, `permission_prompt_impl.cc`, `javascript_dialog_impl.h` and `javascript_dialog_impl.cc`, where these stood as comments. The files keep their licence notice, the namespace closers that clang-format writes and the include guard.

- **`CreatePermissionPrompt`** (was `PermissionPromptImpl::InstallFactory`): Core's definition, in `permission_prompt_impl.cc`. Chrome calls it for every permission request and gets a `PermissionPromptImpl`.
- **`CreatePermissionPromptContentScrim`**: Core's definition returns no scrim. Only Chrome's embedded prompt asks its flow model for one, and that prompt is never made. ArcCore links no scrim view; what its own definition returns was not traced.
- **`ShouldShowPermissionPromptEvenIfOmniboxEditedOrEmpty`**: Core's definition keeps Chrome's answer, for the caller Chrome's WebUI location bar still has. It stood in the same Chrome file as the two factories.
- **`JavaScriptTabModalDialogManagerDelegateDesktop::CreateNewDialog`** (was half of `InstallJavaScriptDialogFactories`): Core's definition, in `javascript_dialog_impl.cc`. Chrome's manager calls it for every alert, confirm and prompt and gets a `TabModalDialogImpl`.
- **`PermissionPromptImpl`**: The prompt for every permission request a page makes, in place of Chrome's Views prompts, which need a `BrowserView` (ADR 0008 §4). As Arc's: it carries the request to the page's observer and the reply back, and reports its close when Chromium takes it down.
- **`PermissionPromptImpl::PermissionPromptImpl`**, at the posted `Show`: As Arc's: shown from a task, once the request manager has taken the prompt; a reply before that would be dropped.
- **`PermissionPromptImpl::Show`**, at `if (!page_)`: As Arc's when the page has no UI delegate: the request is dismissed.
- **`PermissionPromptImpl::Reply`**: Each call can delete this prompt.
- **`PermissionPromptImpl::UpdateAnchor`**: As Arc's prompt: Chromium need not ask it to move.
- **`PermissionPromptImpl::GetTabSwitchingBehavior`**: As Arc's: a tab switch takes the prompt down and asks again on return, so nothing counts as ignored.
- **`TabModalDialogImpl`**: Chrome's `TabModalDialogManager` owns the policy; this view only carries the dialog to the page's observer and the reply back. Deletes itself.
- **`TabModalDialogImpl::TabModalDialogImpl`**, at the posted `Show`: The manager stores the view after `Create()` returns; a reply before that would be dropped.
- **`AppModalDialogImpl`**: Chrome routes beforeunload through the app-modal queue. Deletes itself, as Chrome's views do.
- **`AppModalDialogImpl::Create`**, at `ActivateContents`: As Chrome's views: the asking tab comes forward when the dialog is made.
- **`InstallAppModalDialogFactory`** (was the other half): Makes Chrome's app-modal manager build an `AppModalDialogImpl` for every beforeunload, through the manager's public setter. Called after Chrome has installed its own factory.

Return to the [feature inventory](../README.md).
