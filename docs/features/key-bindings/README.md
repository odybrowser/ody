# Shortcuts

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

Every shortcut is a main menu item's, as in Arc, and each can be changed in
Settings ▸ Shortcuts. While a page has the keyboard, the page gets a key before
the app does, and the menu only the keys the page leaves; a binding's priority
says which shortcuts are the exception.

## Bindings

A menu item that carries one of Arc's binding IDs is a bindable action: its
title is the action's name and its key and priority the defaults. At launch
`KeyBindingMenuManager` registers them with `KeyBindingsClient`, which then
reads the user's overrides, and from then on each item's key follows its
binding, a tenth of a second after a change as Arc's.

| | As Arc |
| --- | --- |
| A binding | `valid` with a shortcut, in `conflict` with the actions that share it, or `unset` |
| A conflict | Not refused. Every action on the shortcut loses its menu key until one is changed |
| An override | A binding whose shortcut or priority is not its default. Set back by hand, it is the default again |
| Never a user's | ⌘Z, ⇧⌘Z, ⌘X, ⌘V, ⌘A, ⌘I, ⌘B, ⌘U and ⌥⇥ |
| The file | `StorableKeyBindings.json` in the data directory: `{version, userOverrides}` in Arc's coding, the overrides only |

The IDs are Arc's where the action is: `newTab`, `archiveTab`, `showSidebar`,
`pinTab`, `cycleNextTab`, `item1` to `item9` and so on. An action Ody has under
another name keeps Ody's menu title.

A shortcut is a key as a character and the four modifiers. A key press is read
as Arc reads one: under Command without Control or Option the key as typed,
whatever Shift does, so a layout that turns Latin under Command still matches;
otherwise the key without its modifiers; a special key under one spelling (Tab
is "⇥" whether the event says tab or back-tab); and the key code's character
when the event has none. That last table is Arc's: the US character of each
key, a glyph for a special key, AppKit's code point for a function key.

## Priority

| Priority | In Settings | Who gets the key |
| --- | --- | --- |
| `overrideWebView` | Prefer Ody | The menu. The page never sees it. |
| `promptAfterConsumedByWebView` | Use Both | The page. If it consumes the key, Ody asks, and a second press runs the action. |
| `low` | Prefer Websites | The page, and the menu what the page leaves. |

The defaults are the items' in Arc's menu. Overriding: ⌘T, ⇧⌘T, ⌘N, ⌘L, ⌘W,
⇧⌘W, ⌘[, ⌘], ⌥⌘↓, ⌥⌘↑, ⌃⇥, ⌃⇧⇥, ⌘H, ⌘M and ⌘Q. Prompting: ⌘S, ⌘D, ⇧⌘D and
⌘O. Everything else is the page's first.

The browser window's content sits in a `KeyboardShortcutInterceptionView`.
AppKit offers a key press to the window's views before the main menu, which is
how the page takes it. For a shortcut that overrides the page this view answers
no without asking the views inside it, so AppKit goes on to the menu. It reads
the live bindings, so a rebound action's new key is kept from the page and its
old one no longer is.

A shortcut whose menu item is disabled at that moment is not taken by the
menu, and AppKit then gives the key to the page: ⌘[ on a tab with nowhere to go
back to, for one.

## The prompt

When a page consumes a key down that is a prompting binding's shortcut, a
toast comes over the page: the key caps, "again to" and the menu item's title
at that moment, with "Edit the shortcut" under it.

- The same shortcut again while the toast is up runs the menu item. The page
  has had that key too.
- The menu item is the first that has the shortcut, as Arc's lookup. An
  action moved to a key an earlier item that is no binding holds, ⌘C and
  Copy, asks for and runs that item.
- The toast stays its 5 seconds whatever is pressed, and once it is gone the
  next press asks again.
- Another prompting shortcut takes the toast's place and the wait with it.
- "Edit the shortcut" closes the toast and opens Settings ▸ Shortcuts on the
  binding.
- A key consumed in a frame of another site, which has a process of its own,
  asks nothing, as in Arc. A frame of the page's own site does.

The engine reports a consumed key from the page's main widget: the key's code
and modifiers of an event the page acked as consumed, and which of the key's
events it was, as ADK's `underlyingEventType`. The prompt goes by the raw key
down; a [Peek's Escape](../peek/README.md) goes by the key down and the char. Chromium's own
input observer gives it; where ArcCore takes its report from isn't known, so
the hook is Ody's choice and the behaviour Arc's. The shortcut is looked up by
the key's code through Arc's table, so by the key and not by what the layout
types with it.

The toast is drawn as Arc draws its own with the new toast background off,
which is how Arc ships: the Space theme's colour, or the mean of its
gradient's, at 0.8 over a light material, a sheen of white or black by the
colour's lightness, black or white text to match. It sits 8 pt in from the
page's top and right, a Peek's page too, and comes and goes on one spring.
Arc's is a child window; Ody's is in the window's own view tree, where a page
can be drawn over.

## Settings ▸ Shortcuts

Arc's pane at its measures, for the actions Ody has.

- “Learn the Essential Shortcuts” opens Ody’s guide to six common actions. It
  shows their current bindings, including conflicts and unassigned shortcuts.
- The list is sorted by name under "Customized Shortcuts" and "Default
  Shortcuts". The search field matches names, and shortcuts written as words,
  symbols or joined by "+" ("cmd+t", "⌘T", "ctrl tab").
- A row's key caps are its recorder. A shortcut needs Control, Option or
  Command, or a function key. Delete unsets, Escape and Tab leave it as it was,
  and a shortcut a user may not set is refused.
- A conflict shows a red badge on each row, whose card names the other action,
  and the menus offer Remove Conflicting Shortcut.
- The detail side has the selected binding's caps, Arc's description of it, the
  priority while it has a shortcut, and Reset Shortcut to Default. With nothing
  selected it offers Reset All Shortcuts. Extension Shortcuts… opens the
  engine's page for them.

## Not here

- Arc's note on a shortcut the system also holds, a binding for each Space,
  and the switches of features Ody lacks
  (Capture, Little Arc, the ninth sidebar item).
- Arc’s dark colours for the toast and the pane’s conflict and selection states.
  The dark reference shows the pane with no action selected.
- Arc's second lookup table for a key from a string, whose contents weren't
  read; a shifted symbol such as ⌘} is kept as written.
- Arc's flag-gated Cycle Tab Forward and Backward. The flag is off in Arc as it
  ships, where the two have no key and no row in Settings.
- Windows other than the browser window that hold a page: picture-in-picture
  and an extension's popup. Arc's view is in its browser window's content
  only.

| Layer | Holds |
| --- | --- |
| UI | `Features/Commands/macOS/KeyBindings/`: the shortcut and Arc's key table, the binding model, the client with its file, the menu manager, the interception view. `Features/Settings/macOS/`: the Shortcuts pane and its recorder. `Features/Toasts/`: the toast. The queued menu item and the consumed-key answer in `Features/Windows/macOS/KeyConsumption.swift`; the IDs and priorities in `Features/Commands/macOS/Menus/` |
| ODK | A page's `consumedKey` event; the stub page's "Consume shortcuts" |
| Core | A page's consumed key events, from its main widget's input acks |

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Shortcut files

From `KeyBindings/ARCKeyboardShortcut.swift`, now `Features/Commands/macOS/KeyBindings/ARCKeyboardShortcut.swift`.

- **`ARCKeyboardShortcut`**: Arc's `ARCKeyboardShortcut`, stored under its names: the key as a character and the four modifiers.
- **`ARCKeyboardShortcut.shortcutsForbiddenForUsers`**: Arc's `shortcutsForbiddenForUsers`: never recorded, never loaded and never kept from a page.
- **`ARCKeyboardShortcut.init`**: As Arc reads a menu item's: lower case, Shift for an upper-case key, and one spelling for a special key.
- **`ARCKeyboardShortcut.?`**: As Arc's `NSEvent.keyboardShortcut`. The key is `characters` under Command without Control or Option, whatever Shift does, which a layout that turns Latin under Command gives in Latin; otherwise the key without its modifiers; and the key code's character when the event has none.
- **`ARCKeyboardShortcut.?`**: As Arc reads a key a page consumed: by the key itself, not by what the layout types with it.
- **`ARCKeyboardShortcut.menuKeyEquivalent`**: What `NSMenuItem.keyEquivalent` takes for the key.
- **`ARCKeyboardShortcut.symbols`**: One string per key cap: the modifiers in the system's order, then the key.
- **`KeyCode`**: Arc's `KeyCode` with its `keyToCharacterMapping`: the US character of each key, a glyph for a special key and AppKit's code point for a function key.
- **`KeyCode.menuCharacters`**: AppKit's spellings of the special keys, by their glyph.
- **`KeyCode.character`**: As Arc's `keyCodeToCharacter`: the table, and for a key outside it the current Latin layout's character.
- **`NSMenuItem.keyboardShortcut`**: As Arc's `NSMenuItem.keyboardShortcut`.

From `KeyBindings/KeyBinding.swift`, now `Features/Commands/macOS/KeyBindings/KeyBinding.swift`.

- **`KeyBindableAction`**: Arc's `KeyBindableAction`: the ID its menu item carries and the item's title when it registered.
- **`KeyBinding`**: Arc's `KeyBinding`, coded as Arc stores one.
- **`KeyBinding.Priority`**: Who gets the shortcut while a page has the keyboard.
- **`KeyBinding.Priority.low`**: The page, and the menu what the page leaves.
- **`KeyBinding.Priority.promptAfterConsumedByWebView`**: The page; when it consumes the key, a prompt, and the menu on a second press.
- **`KeyBinding.Priority.overrideWebView`**: The menu, and never the page.
- **`KeyBinding.DefaultAttributes.typeTravelTriggers`**: Arc's Type Travel phrases, which Ody has none of; kept for the file's shape.
- **`KeyBindingsState`**: Arc's `KeyBindingsState`. Only a valid binding's shortcut is in the two lookups.
- **`StorableKeyBindings`**: Arc's `StorableKeyBindings.json`: the bindings the user changed, and nothing for one left at its default.

From `KeyBindings/KeyBindingMenuManager.swift`, now `Features/Commands/macOS/KeyBindings/KeyBindingMenuManager.swift`.

- **`KeyBindableMenuItem`**: A menu item with what Arc's nib gives its own as runtime attributes: the ID of its bindable action and who gets its shortcut over a page.
- **`NSMenu.firstItem`**: As Arc's `firstItem(with:)`, through the submenus. It goes by the shortcut, so an earlier item with the same key wins even when it is no binding, as Copy does over an action moved to ⌘C.
- **`KeyBindingMenuManager`**: Arc's `KeyBindingMenuManager`: the main menu's items register as the bindable actions, their keys the defaults, and each item's key then follows its binding.
- **`KeyBindingMenuManager.init`**, at `Task { @MainActor in`: As Arc's, the bindings come once more through the debounce, after AppKit's launch moved Enter Full Screen's key to fn-F.
- **`KeyBindingMenuManager.observeBindings`**: Debounced by a tenth of a second, as Arc's.
- **`KeyBindingMenuManager.applyBindings`**: An item whose binding is unset or in conflict has no key.

From `KeyBindings/KeyBindingsClient.swift`, now `Features/Commands/macOS/KeyBindings/KeyBindingsClient.swift`.

- **`KeyBindingsClient`**: Arc's `KeyBindingsClient`: the bindable actions, their shortcuts and priorities, and the user's overrides.
- **`KeyBindingsClient.registerAction`**: As Arc's, for a menu item at launch: its key and priority are the action's defaults.
- **`KeyBindingsClient.unregisterAction`**: For an action that goes while Ody runs, as a Space's place in the Spaces menu does.
- **`KeyBindingsClient.registerUserOverrides`**: As Arc's load: an entry counts for a registered action and a shortcut a user may set, and conflicts are worked out again, not taken from the file.
- **`KeyBindingsClient.set`**: As Arc's `set(shortcut:for:source:publishState:)`. A forbidden shortcut is refused to a user, a binding back at its default is no override whoever set it, and every action sharing a shortcut is in conflict.
- **`KeyBindingsClient.publish`**, at `guard didRegisterUserOverrides, next.userOverrides != overrides else { return }`: Not before the file was read, so an empty state is never written over it.

From `KeyBindings/KeyboardShortcutInterceptionView.swift`, now `Features/Commands/macOS/KeyBindings/KeyboardShortcutInterceptionView.swift`.

- **`KeyboardShortcutInterceptionView`**: Arc's `KeyboardShortcutInterceptionView`, the window's content. A shortcut that overrides the page is refused here without the subviews being asked, so AppKit takes it to the main menu and the page never gets the key. Which shortcuts those are follows the bindings, and is never one a user may not set.
- **`KeyboardShortcutInterceptionView.hitTest`**, at `if let window, let popover = siteControlsContent?.window,`: Chromium can receive tracking events under the popover and hit-tests this window before forwarding them.
