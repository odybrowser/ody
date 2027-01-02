# Space theme editor

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A Space's theme is made in Arc's theme editor. It opens from Spaces ▸ Edit
Theme…, from Edit Theme Color… in the Space menu (the Space name's and the dock
item's), from a Library card's brush, and from Choose a Theme in Create a Space.

## Where it opens

- **From the menus** it hangs off the sidebar's right edge, level with the
  pointer, with no arrow. With the sidebar hidden, the floating sidebar comes
  out for it and stays out until it closes.
- **From the Library**, a card being the Space's sidebar, it hangs off the
  card's right edge the same way.
- **From Create a Space** it points at the Choose a Theme row.

It is a transient popover, as Arc's. A click outside closes it, and so does
Escape, unless a page has the keyboard.

## What it holds

The editor keeps what Arc's does: a key colour, how many colours (one to
three), the wheel the others are turned on, the intensity, the texture and its
amount. The theme is built from those as Arc builds it:

- **One colour** is a single colour. **Two** are a gradient from the key colour
  to one turned 180°. **Three** turn the others 150° and 210°, and the third
  fades in over the gradient from the top.
- **The page-two presets** are three close colours: turned 40° and −40°.
- **Both palettes** the chrome draws in come from the key colour, and so does
  whether the sidebar's content is light or dark, by its contrast with the two
  title colours.

Themes Arc's editor saved, rebuilt this way, come back colour for colour.
Opening the editor on a Space builds its state from the Space's
theme; the second and third colours are always worked out again from the key.

## The controls

- **The pad.** A tap or drag sets the key colour: the angle is the hue, the
  distance from the centre the lightness. − and + remove and add colours;
  removing the last removes the theme, with its texture.
- **The presets.** Five pages of nine, in Arc's order: Arc's brand colours,
  the same as three close colours, then pastel, drab and greys. A preset keeps
  the intensity and texture. The window keeps the page for all its editors.
- **The intensity wave**, 0 to 1, 0.8 for a new theme.
- **The dial.** Dragging round it, or clicking the ring, sets the texture's
  amount in steps of 0.05, a full turn being 1. A click in the centre turns the
  texture on at 0.8, then moves through grain, sand, denim and tweed, then off.
- **Automatic, Light and Dark** set the app's appearance, as View ▸ Appearance
  does. They leave the theme alone, as in Arc.

The trackpad taps as the intensity passes each fifth and the dial each tenth.

## Live, then saved on close

The window draws the Space in the editor's theme while it is open, on every
change. The Space keeps its saved theme until the editor closes, however it
closes, and there is no Cancel. Each change is its own "Update Theme" step on
Edit ▸ Undo, and ⌘Z works with the editor open.

In Create a Space, the whole window shows the chosen theme before Create, and
the Space is made with it. The Create Space button is drawn in the theme's
darkest colour, as Arc's is.

## Ody's own

- Opening the editor from a Space's menu shows that Space first.
- Changes made in Create a Space's editor file no undo steps; where Arc's go
  isn't traced.
- The icons, knobs, dot grid and dial are drawn by Ody, after Arc's measures;
  Arc's images and animations aren't used.
- Arc's editor also moves the colour into a light or dark range when told to
  force an appearance. Nothing in Arc was found to send that, so Ody leaves it out.
- The command bar's Edit Theme… row waits for the command bar's actions.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Control views and native code

From `App/SpaceMenu.swift`, which is gone. Its members are in `Features/Controls/macOS/PlatformContextMenu.swift`, `Features/Controls/macOS/PointerMenuButton.swift`, `Features/Spaces/macOS/SpaceMenu.swift`, `Features/Controls/macOS/MenuActionItem.swift`.

- **`SpaceMenu`**: Arc's Space menu, in its order. AppKit's, as Arc's is: a SwiftUI menu can't show a submenu disabled. A Library card's leaves out Manage Spaces…, as Arc's does. What Ody doesn't have yet is listed disabled. As seen in Arc, the card of a window's own Space lists them all enabled too, with Show Space Header where Export is. Ody's own: what acts on the Space is off there, as what Arc's do to such a Space wasn't tried.
- **`SpaceMenu.destinations`**: As Arc's builder reads: only with another Space to take the folder.
- **`SpaceMenu.profiles`**: As Arc, by name here, where Settings and Change Profile keep the engine's order.
- **`SpaceMenu.init`**: From the sidebar, the icon picker opens at the Space's name.
- **`PointerMenuButton`**: A menu at the pointer, as Arc pops up the Space menu's "⋯" and the toolbar's Split View menu with the click's event.
- **`View.spaceContextMenu`**: Opens the Space menu on a right-click or Control-click over this view, except over views marked with `sidebarMenuExclusion()`. After open-arch: SwiftUI's context menu can't hold an AppKit menu, and a view watching for it is laid out where it would be, clipped or not, so one off the sidebar is turned off.
- **`View.platformContextMenu`**: An AppKit menu on a right-click or Control-click over this view, which keeps the Space menu shut, as Arc's sidebar items have.
- **`NSView.contains`**: A view in SwiftUI can report a visible rect larger than its bounds.

### Space views and native code

From `SpaceCreation/SpaceCreationView.swift`, now `Features/Spaces/macOS/SpaceCreationView.swift`.

- **`SpaceCreationView`**: Arc's `SpaceCreationView`, as measured on Arc: 36 pt cards 14 pt in from the sidebar's edges and 8 pt apart, the name field lighter than the other two, Create Space and Cancel at the bottom. After Create Space it plays Arc's splash: the form fades, the header artwork drops, doubles and flips into a 🙌 card, a glow pulses, the card fades, and the Space is made, 2.18 s after the click.
- **`SpaceCreationView.artworkTop`**: Where the header artwork rests, as measured on Arc, and its height.
- **`SpaceCreationView.focusesName`**: On once the panel rests: faded in, with the pager settled after the pull. As Arc: the name then has the caret. Off for the copy that fades out once the panel has gone.
- **`SpaceCreationView.body`**, at `.onChange(of: focusesName, initial: true) {`: Ody's own: the name takes the keyboard the first time the panel rests and not again, so a swipe that turns back and a change elsewhere in the panel leave it as it was. Asked as the panel appeared, it did not take after the pull.
- **`SpaceCreationView.body`**, at `.onChange(of: nameFocused) {`: A click that gives or takes the caret while the panel fades in stands: the panel coming to rest does not undo it.
- **`SpaceCreationView.form`**, at `.background(ClickAwayMonitor(`: As Arc: a click on a blank part of the panel takes the caret from the name and keeps the draft. Ody's own: so does a press anywhere else in the window outside the field, the icon well and the card's edge beside it included, and the press still reaches what it lands on. A click on the name gives the caret back. Neither this nor the caret after the pull has been seen in a running build.
- **`SpaceCreationView.rest`**: As measured on Arc: the card ends centred across the sidebar, 12 pt below the panel's middle.
- **`SpaceCreationView.body`**, at `.task(id: editing) {`: As measured on Arc, from the click: the artwork moves from 0.3 s, the glow at 1.33 s, the card fades from 1.775 s, and the Space is made at 2.18 s.
- **`SpaceCreationView.form`**, at `.background(`: As Arc: its popover points at the row, and what is chosen shows on the window before Create.
- **`SpaceCreationView.createColor`**: As measured on Arc: #1F2AFF on its default theme, light or dark, and a dark green on its green preset; both are the darkest entry of the chosen theme's palette.
- **`SpaceCreationView.card`**: As measured on Arc: the cards are the theme's ink at about 4.5 % in light and white at about 11 % in dark.
- **`SpaceCreationArtwork`**: Arc's header artwork: three cards with 🌴, 💻 and 📚. Turned over by `flip` it is one white card with 🙌, with a glow that pulses once, blue in light and white in dark.
- **`SpaceCreationStyleEditorView`**: The editor over the Create a Space panel's theme. Ody's own: its changes file no undo, as where Arc's go from there isn't traced.

From `App/SpaceManagementCardHeader.swift`, now `Features/Spaces/macOS/SpaceManagementCardHeader.swift`.

- **`SpaceManagementCardHeader.rowFill`**, at `profileMenu`: As measured on Arc: the badge ends 191.5 pt from the card's left, well short of the brush.
- **`SpaceManagementCardHeader.body`**, at `.frame(height: 34)`: As measured on Arc: the name, badge and brush are centred 25 pt below the card's top.
- **`SpaceManagementCardHeader.well`**, at `SpaceIconGlyph(icon: icon)`: As measured on Arc: in the card's `maxContrastColor`, like the sidebar's template icons.
- **`SpaceManagementCardHeader.profile`**, at `HStack(spacing: 3.75) {`: As measured on Arc: a 14 pt icon 6 pt in, the name 3.75 pt after it.
- **`SpaceManagementCardHeader.profileMenu`**, at `.onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotifica …`: The native menu starts tracking on mouse-down, before SwiftUI reports a press.

From `SpacesMainMenuProvider.swift`, now `Features/Spaces/macOS/SpacesMainMenuProvider.swift`.

- **`SpacesMainMenuProvider`**: Arc's `SpacesMainMenuProvider`: an item in the Spaces menu for each Space, titled with its name, whose binding goes by the Space's place, as Arc's `spaceBindingID(for:)` does.
- **`SpacesMainMenuProvider.updateItems`**: As in Arc's menu, ⌃1 to ⌃9 by place and none past the ninth. Ody's own: the binding of a place no Space holds any more goes with it.

### Theme rules

From `SpaceStyleEditor/SpaceStyleEditor.swift`, which is gone. Its members are in `Features/Themes/SpaceStyleEditor.swift`, `Features/Themes/SpaceStyleEditor+Theme.swift`, `Features/Themes/SpaceStyleEditor+Gestures.swift`, `Features/Themes/macOS/ThemePresets.swift`.

- **`SpaceStyleEditor`**: Arc's `SpaceStyleEditor`: the theme editor's state, what each of its controls does to it, and the theme it makes. Each change that Arc files for undo returns the state it changed from.
- **`SpaceStyleEditor.gestureStart`**: Arc's `undoStack`: the state a gesture started from, until it ends.
- **`SpaceStyleEditor.ColorSet`**: Arc's `SpaceStyleEditorColorSet`.
- **`SpaceStyleEditor.NoiseGesture`**: Arc's `didUpdateNoiseFactor` gestures, which round, file undo and tap the trackpad differently.
- **`SpaceStyleEditor.knobs`**: Where each colour's knob sits on the pad, the key's first: the angle is the hue, clockwise from the right, and the distance from the centre, in half the pad's width, is the lightness's place in the pad's range.
- **`SpaceStyleEditor.didDragColorKnob`**: A tap or drag on the pad, in half the pad's width from its centre, y down.
- **`SpaceStyleEditor.didEndGesture`**: The end of a pad, intensity or dial drag: one undo step for it, if it changed anything.
- **`SpaceStyleEditor.didRemoveColor`**: As Arc: under two colours the wheel is complementary again, and the last colour goes with the noise and texture too.
- **`SpaceStyleEditor.didUpdateNoiseFactor`**: A drag around the dial is a gesture, one undo step when it ends; a click on the ring is one at once. Both round to 0.05, and only the drag taps the trackpad.
- **`SpaceStyleEditor.didTapNoiseKnob`**: As Arc: with no noise the dial's centre turns it on at 0.8; with noise it moves to the next texture, and after the last turns the noise off.
- **`SpaceStyleEditor.tap`**: As Arc: one tap each time a move crosses a multiple of the step, ends included.
- **`SpaceStyleEditor.theme`**: Arc's builder: none without a colour, a single colour, or a gradient whose third colour is an overlay that fades in from clear. Both palettes come from the key colour, and so does whether the sidebar's content is dark, by contrast with the two titles under Arc's default bias of 0.
- **`SpaceStyleEditor.theme`**, at `if state.hasSameColors(as: initialState) {`: Saved gradients can carry colors and palettes the editor's wheel cannot reproduce.
- **`EditorColor`**: A colour as Arc's editor works on it: the hue, saturation and lightness of its Display P3 components.
- **`EditorColor.turned`**: As Arc, turned in the colour's own space.
- **`SpaceStyleEditor.presetPages`**: Arc's 45 presets in its order, nine to a page: its brand colours, the same again as three close colours, then its pastel, drab and grey ones. Ody's own constants, from the values in Arc's colour assets.

### Theme views and native code

From `SpaceStyleEditor/SpaceStyleEditorView.swift`, now `Features/Themes/macOS/SpaceStyleEditorControls.swift`.

- **`SpaceStyleEditorView`**: Arc's `SpaceStyleEditorView`, laid out as measured on Arc 1.174: a 356 × 508 body with the 340 pt pad 8 pt in, the Automatic, Light and Dark buttons and − / + inside the pad, the preset row, the intensity wave and the texture dial. Ody draws its own dot grid, icons, knobs and dial.
- **`SpaceStyleEditorView.body`**, at `.background(WindowMaterial(material: .popover, blendingMode: .behindWindow, state: . …`: As Arc's: AppKit's popover material over the window behind it, so the theme being made shows through.
- **`ColorPad`**: Arc's pad: a tap or drag anywhere sets the key colour, even over a companion's knob.
- **`ColorPad.unit`**, at `.animation(`: As measured on Arc: a preset's knob glides to its place in about 0.11 s; a drag's follows the pointer.
- **`DotGrid`**: Ody's own grid, after Arc's: 1 pt dots 4.25 pt apart, 80 across the pad.
- **`ColorKnob`**: As measured on Arc: the key's knob is a 35 pt disc in a 5 pt white ring, a companion's a 21 pt one in 3 pt.
- **`PadButton`**: As measured on Arc: 32 pt square buttons with a 16 pt glyph; hover draws the fill a lit one has.
- **`PresetRow`**: Arc's preset row: nine swatches a page between ‹ and ›, the window's page shared by its editors.
- **`IntensityWave`**: Arc's `SineSlider`: the wave grows with the value, strong up to the knob and faint after it, and the knob widens from 12 × 45 pt at 0 to 26 × 58 at 1, as measured. With no colour it has no knob.
- **`NoiseDial`**: Arc's noise dial, as measured: 20 dots every 18° on a 32 pt radius, lit from the top round to the knob, a white pill on the ring, and a 39 pt centre that shows the texture. A drag round it sets the noise, a click on the ring sets it there, and a click on the centre cycles the texture.
- **`NoiseDial.fraction`**: As Arc's dial: a full turn from the top, clockwise, is 1.

From `SpaceStyleEditor/SpaceStyleEditorPopover.swift`, now `Features/Themes/macOS/SpaceStyleEditorPopover.swift`.

- **`SpaceStyleEditorPopover`**: Arc's `styleEditPopover`: a transient popover round the editor, sized by it. It closes on a click outside, and on Escape unless a page has the keys, as measured on Arc. ⌘Z and ⇧⌘Z inside it reach the window's undo manager.
- **`SpaceStyleEditorPopover.init`**, at `if hidesArrow, popover.responds(to: NSSelectorFromString("setShouldHideAnchor:")) {`: As Arc: its arrow is hidden through AppKit's private `shouldHideAnchor`.
- **`SpaceStyleEditorPopover.close`**: Without `notifying`, for a close its owner asked for.
- **`SpaceStyleEditorPopover.didClose`**, at `Task { @MainActor in self.onClose() }`: After the view update a close can come in, from a SwiftUI anchor going away.
- **`SpaceStyleEditorAnchor`**: Hangs the editor from the view it backs: pointing at it, or, as from Arc's sidebar, off its right edge at the pointer's height with no arrow. The dock's "+" menu hangs above its own the same way.

From `Theme.swift`, now `Features/Themes/macOS/Theme.swift`.

- **`Theme`**: What the window's chrome is drawn in over a Space's theme.
- **`Theme.folderBackFill`**: Arc's `palette.foregroundSecondary`, the back fill of `FolderIconView`.
- **`Theme.multiSelectedCard`**: Arc's `TabCellBackgroundMutiselected`.
- **`Theme.modalButtonFill`**: Arc's modal buttons (`ModalButtonStyle`): the palette's `backgroundExtra` under its `foregroundPrimary`, which is darkened in a light scheme by however far its luminance passes 0.4.
- **`Theme.bannerButtonFill`**: Under Arc's update banner button: the palette's `cutoutColor` in a dark scheme and its `maxContrastColor` in a light one, or Arc's `BrandBlue` where that is a grey.
- **`Theme.loadingTrackOpacity`**: Arc's loading track is fainter under a dark foreground.
- **`Theme.init`**: As measured on Arc over several themes: text takes the palette's title, and the greys and fills are black over a light theme and white over a dark one.
- **`Theme.dockInk`**: Arc's `ForegroundSecondary`, which the dock's dots and resting icons are drawn in at `dockRestAlpha`.
- **`Theme.promptGlyph`**: As measured on Arc: the URL field's magnifier.
- **`Theme.dockHoverFill`**: ARCUI `GrayA4`.
- **`Theme.toolbar`**: The system's colours, where no theme reaches: the Peek's toolbar.
- **`Theme.init`**: Over the page's colour on its toolbar, as Arc's `brightnessProfile`: text and icons are white at 0.75 or black at 0.6, whichever has the higher WCAG contrast over it, white on a tie, whatever the app's appearance. The dimmer inks and the fills are Ody's own.
- **`EnvironmentValues.windowColorScheme`**: The window's own light or dark, where the chrome has taken its theme's.

From `WindowSurface.swift`, now `Features/Themes/macOS/ThemeColorsView.swift`.

- **`WindowSurface`**: A theme's background behind the sidebar and around the page, stacked as Arc's is: the window's material, an underlay, the colours at the alpha their intensity gives, then the texture. The material shows the desktop only while the window is active, so an inactive window is opaque, as Arc's.
- **`WindowSurface.Renderer`**: Arc's `WindowBackgroundViewRendererType`: the window draws with its Metal renderer, the Library's cards with its SwiftUI one (`WindowBackgroundViewLegacy`), whose gradient runs from corner to corner.
- **`WindowSurface.next`**: Arc's `.transitioning` pair during a swipe between Spaces: the next Space's background and how far toward it. Its colours cross-fade with these, as measured on Arc, uniformly and in encoded values, and its material goes over this one's at the progress where the two differ, as Arc's foreground frame does.
- **`WindowSurface.window`**: The window in this surface's space, for a part of the window's background drawn elsewhere: the floating sidebar's.
- **`WindowSurface.body`**, at `WindowMaterial(material: background.material, blendingMode: .behindWindow, state: .a …`: Once every behind-window material in a window has gone inactive, those that come back don't draw while a screen share filters windows, and the page shows through the floating sidebar. One point held active under them prevents it.
- **`WindowSurface.alpha`**: Arc's underlay goes by its view's appearance, not the theme's: the window's, or a Library card's, which Arc sets from that Space's theme.
- **`WindowSurface.texture`**: Arc's texture gains, a quarter as strong in an inactive window.
- **`WindowTheme.Background.material`**: Arc passes the raw values of the deprecated light and dark materials.
- **`WindowTheme.Background.alpha`**: A basic colour has no intensity and covers by its own alpha, as Arc's background without a theme shows.
- **`ThemeColors`**: A theme's colours, computed as Arc's shader lays them: the base colours mixed in Oklab from the top left corner to the bottom right at 45° whatever the window's shape, and done three quarters of the way; the overlay colours top to bottom over them in linear light; and the whole over the underlay in sRGB's encoding. In a bitmap of Ody's own, because a theme's colours may leave sRGB, where SwiftUI's layers would clamp them.
- **`ThemeColors.Bitmap.skew`**: The bitmap's x axis is distance along the base gradient, its y axis the vertical overlay. Shear it into the window so a live resize only moves the layer; its colours stay the same.
- **`ThemeColors.over`**: As Arc: a clear overlay colour takes the other's hue, so the ramp fades in rather than through grey.
- **`ThemeColors.layer`**: A basic colour that is clear covers nothing.
- **`ThemeColors.color`**: A layer's contents lose what lies outside their colour space, so the bitmap is in Display P3, which Arc's theme colours are picked in.
- **`ThemeColor.displayP3`**: Linear sRGB to linear Display P3.
- **`ThemeColor.cones`**: Oklab's published matrices: linear sRGB to cone responses, and their cube roots to lightness and two opponents.

From `WindowTheme.swift`, which is gone. Its members are in `Features/Themes/macOS/ThemeDefaults.swift`, `Features/Themes/macOS/AppKitThemeColors.swift`, `Features/Themes/macOS/ThemeColor+AppKit.swift`, `ui/Sources/OdyDomain/Themes/WindowTheme.swift`.

- **`WindowTheme`**: A Space's theme, in the shape and under the names Arc stores as `customInfo.windowTheme`.
- **`WindowTheme.Background.isVibrant`**: Kept as Arc stores it: true on themes from its editor, false on its default. What reads it isn't traced.
- **`WindowTheme.Style`**: Arc stores this level over the colour styles; no other case of it has been seen.
- **`WindowTheme.ColorStyle.basicColor`**: Arc's built-in themes use it and its editor doesn't. How Arc draws and stores it isn't traced.
- **`ThemeColor`**: Extended sRGB, as Arc stores a theme's colours: a component may leave 0…1.
- **`ThemeColor.init`**: Arc reads its hex colours as Display P3.
- **`WindowTheme.`default``**: Arc's theme for a Space without one, with the values its binary builds it from: a light and a dark gradient, and the palettes of its brand blue.
- **`WindowTheme.brandBlue`**: Arc converts its brand colour before deriving from it, so the palette's steps run in extended sRGB.
- **`WindowTheme.AppearanceBased.unthemed`**: What Arc's window background shows until it is given a theme, with the values its binary builds it from: a basic colour, light or dark, over the material.
- **`WindowTheme.incognito`**: Arc's `WindowTheme.incognito`, with the values its binary builds it from: a basic colour, dark in either appearance, and the palettes of the default theme. Arc leaves its translucency style and content appearance nil, which in a window forced dark resolve to the dark ones.
- **`WindowTheme.PrimaryColorPalette.init`**: Arc's rule: each entry is the key colour, moved in 1 % steps of HSL lightness until its luminance is in the entry's range. Both are worked on the colour's own components, so a Display P3 key steps in P3.
- **`WindowTheme.SemanticColorPalette.init`**: Arc's rule: its interface colours are entries of the primary palette, or blends of its darkest and lightest over white or black.

From `SharedAppFeature/AppAppearance.swift`, now `Features/Themes/macOS/AppAppearance.swift`.

- **`AppAppearance`**: Arc's app-wide appearance: its `appearance` default holds Aqua or DarkAqua, and Automatic removes it to follow macOS. `NSApp.appearance` carries it to the windows, menus and pages.
- **`AppAppearance.set`**: As Arc's `onSetAppAppearance`.
- **`AppAppearance.current`**: As Arc's menu, from `NSApp.appearance` rather than the default.

### Files outside the feature folders

From `SharedWindowFeature/WindowSpaceStyleEditorPresentation.swift`, which is gone.

- **`WindowSpaceStyleEditorPresentation`**: Arc's `WindowSpaceStyleEditorPresentation`: the theme editor a window has open on one of its Spaces, which the window draws that Space in until it closes.

From `SpaceCreation/SpaceCreationState.swift`, which is gone.

- **`SpaceCreationState`**: Arc's `SpaceCreation.State`: the Create a Space panel a window shows on its `spaceCreation` page. As Arc's, it is kept in memory only.
- **`SpaceCreationState.insertAfter`**: Arc's `insertionIndex`: `.after(SpaceID)`, or nil for `.absolute(-1)`.
- **`SpaceCreationState.spaceStyleEditor`**: As Arc's `spaceStyleEditor`: the theme the Space will be made with, which the window shows meanwhile.
- **`SpaceCreationState.moving`**: The sidebar items Move to ▸ New Space… takes into the Space once it is made.
