# Native controls, tooltips and toasts

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

The controls several features share are in platform folders. Each takes the
values and actions it needs and no window model.

## Where it lives

- `Features/Controls/macOS/` holds Arc's shared controls: the chrome button
  style, the folder icon, the marquee text, the page swipe, the menu
  helpers, the inline rename field, the click-away monitor and the loading
  indicator.
- `Features/Windows/macOS/` holds the window controls: the standard
  buttons, the title-bar strip, the content grabber, window motion and
  placement.
- `Features/ToolTips/macOS/` holds Ody's tooltip. A window's content
  controller that conforms to `ToolTipOwner` supplies the tooltip controller
  and the theme. Other windows get a controller of their own.
- `Features/Toasts/` holds `ToastMessage`, the message values, and
  `ToastCenter`, a window's one toast with its hover hold and dismissal.
  `macOS/` draws it.

The moves changed no control's code beyond its parameters: the content
grabber takes a predicate for when a drag may start, and the tooltip asks
its owner protocol for the theme.

## Decisions that moved with their members

Kept from the files briefs 25–38 and Phase 11 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Control views and native code

From `ARCUI/ARCUIColors.swift`, now `Features/Controls/macOS/ARCUIColors.swift`.

- **`ARCUIColor`**: Colours of Arc's ARCUI asset catalog, light and dark as it has them.

From `ARCUI/CircularProgressView.swift`, now `Features/Controls/macOS/CircularProgressView.swift`.

- **`CircularProgressView`**: Arc's `CircularProgressView`: a 30 pt disc in the theme's cutout colour with a symbol in its strongest, ringed in the strongest as far as the progress goes. Activated, the two colours swap in 0.05 s and the disc then bounces once to 1.15; going back swaps them with no bounce.

`Features/Controls/macOS/ClickAwayMonitor.swift` keeps this member.

- **`ClickAwayMonitor`**: Ody's own. Placed behind a view, it reports a press in the same window that lands outside that view while it is active, and lets the press through.

From `ARCUI/DisplayLinkTicker.swift`, now `Features/Controls/macOS/DisplayLinkTicker.swift`.

- **`DisplayLinkTicker`**: The window's display link, which wants an Objective-C target.
- **`DisplayLinkTicker.start`**: A window's own link rests while the window is off screen.

From `ARCUI/DominantColor.swift`, now `Features/Controls/macOS/DominantColor.swift`.

- **`DominantColor`**: An image's dominant colour, as the ColorThief port Arc uses finds it: modified median cut quantization (MMCQ) over 5 bits a channel.
- **`DominantColor.color`**: The first of `image`'s five palette colours at least `minimumBrightness` bright (HSB), else the first one, as Arc's strategy for a Site Search icon. Every `quality`th pixel counts, and none that is mostly transparent or, with `ignoreWhite`, nearly white. Nil when no pixel counts.
- **`DominantColor.pixels`**: RGBA bytes of the image's bitmap at its own pixels, as ColorThief redraws it.
- **`NSColor.darkened`**: HSL lightness lowered by `amount` and clamped, as the `darkened` Arc applies to a Site Search colour.
- **`MMCQ`**: ColorThief's quantizer, kept step for step so a favicon gives the colour it gives in Arc.
- **`MMCQ.Box.low`**: Inclusive bounds per channel, in 5-bit units. A cut can leave a box with `low` one past `high`: empty.

From `ARCUI/EdgeFeedbackView.swift`, now `Features/Controls/macOS/EdgeFeedbackView.swift`.

- **`EdgeFeedbackView`**: Arc's `EdgeFeedbackView` on the sidebar's trailing edge for the new-Space pull, 85 pt wide. With `reveal` a radial glow twice the view's width slides in until it is centred on the edge, at twice the reveal's opacity, and a 30 pt `CircularProgressView` with a plus slides from 5 pt outside the edge to 12 pt inside. Its ring fills with `progress`, and it is activated once armed.

From `ARCUI/FolderIconView.swift`, now `Features/Controls/macOS/FolderIconView.swift`.

- **`FolderIconNSView.customIconImage`**: Renders either an SF Symbol or an emoji into a 2× alpha mask so `TintableImageLayer`-style masking tints both uniformly in `strokeColor`, matching Arc's `FolderIconView`.

From `SidebarUI/InlineRenameField.swift`, now `Features/Controls/macOS/InlineRenameField.swift`.

- **`InlineRenameTextField`**: On the responder chain while a sidebar row is renamed inline, so window activation leaves it focused.
- **`InlineRenameField`**: AppKit's field, where SwiftUI's took the keyboard from Chromium only after a delay and raced its own focus loss on Return. Ody's own: it holds a floating sidebar out while it is edited.
- **`InlineRenameField.Coordinator.focus`**, at `styledEditor = editor`: The Space name has a neutral selection in Arc. AppKit shares this editor across the window.
- **`InlineRenameField.Coordinator.finish`**: Commits `text`, or cancels without one; `event` is the press that ended the rename.

From `LoadingIndicator.swift`, now `Features/Controls/macOS/LoadingIndicator.swift`.

- **`LoadingIndicator`**: Arc's loading indicator (`ScrimLoadingIndicatorView`) with its values: a 48 by 4 pt pill that pulses every 1.6 s; a load still going after two pulses stretches it into a 128 pt track that a bar crosses every 1.125 s; one that runs 30 s stops showing. Arc's resting grabber is left out.
- **`LoadingIndicator.spring`**: LIKELY: which of Arc's two numbers is the response isn't recovered.
- **`LoadingIndicator.bar`**: Each end crosses in a third of the period, the leading one first; nothing shows for the last third.

From `ARCUI/MarqueeText.swift`, now `Features/Controls/macOS/MarqueeText.swift`.

- **`MarqueeText`**: Arc's `MarqueeText` as its binary draws it (arc-mini-player-extras-static.md §C): one line that stands still while it fits and otherwise, after a delay, runs left without a stop, coming round again after a gap, with its ends faded. A round takes 20 s whatever the text's width. It runs while `isActive`, and the delay starts over each time that begins.

From `ARCUI/MusicalIcon.swift`, now `Features/Controls/macOS/MusicalIcon.swift`.

- **`MusicalIcon`**: Arc's `MusicalIcon` as its binary builds it and as measured live (arc-mini-player-extras-static.md §B, arc-mini-player-extras-live.md §B): notes that rise from behind an icon while its music plays, from an emitter 28 pt larger than the icon on every side. With Reduce Motion the icon stands alone. The two note sprites are Ody's own drawings at the size of Arc's.
- **`ParticleNSView`**: A new emitter shows its notes already under way, which is how Arc's come back after a pause.
- **`ParticleNSView.sprite`**: 12 pixels square whatever the screen, drawn a pixel a point, as Arc's sprites are.

From `ARCUI/NoBackgroundScroller.swift`, now `Features/Controls/macOS/NoBackgroundScroller.swift`.

- **`SpaceScroller.Installer.enabled`**: A legacy scroller reserves row width even while paging. Only an overlay can be removed.

From `ARCUI/PageSwipeController.swift`, now `Features/Controls/macOS/PageSwipeController.swift`.

- **`PageSwipeController`**: Arc's pager: pages side by side along one position in points, moved by a two-finger swipe at half the fingers' distance, one page a gesture at most. On lift a flick goes to the next page its way, a held release to the nearest page, and the page is selected before the spring settles on it. A wheel flips one page.
- **`PageSwipeController.settle`**: The settle as measured in Arc after a held release: its code reads 0.4 and 1.
- **`PageSwipeController.presentationPosition`**: What is shown: past the adjacent page it gives like a rubber band.
- **`PageSwipeController.setPages`**: What is shown stays where it is as pages come and go before it, mid-swipe or mid-spring too. When the page shown goes, the pager settles on `id` from there, as Arc's does when the Create a Space page closes.
- **`PageSwipeController.select`**: A nil velocity starts the spring at rest, as a click or a key does. With an offset the page shows that far from its place at once and springs back. Unnotified, the owner already shows the page's state.
- **`PageSwipeController.select`**, at `stop()`: Stopping tells the owner, which may lay the pages out again: the page's place is read after.
- **`PageSwipeController.firstFrame`**: Draw the first spring position with the Space switch. Waiting for the display link leaves the sidebar at its last drag position while the window lays out the selected page.
- **`PageSwipeController.scrollWheel`**: Whether the pager took the event. A scroll view forwards only the start of a swipe it has no use for, so the pager reads the rest from the window itself, as Arc's does, and hands on what isn't scrolling.
- **`PageSwipeController.scrollWheel`**, at `guard event.timestamp != began else { return true }`: A scroll view at its end hands the same start over a second time once the pager is done with the swipe.
- **`PageSwipeController.banded`**: Arc's rubber band and its inverse, for a spring caught past an end.
- **`PageSwipeController.end`**: Tracking ends once the settle has begun, so the owner never sees the pager at rest in between.
- **`PageSwipeController.flip`**: A wheel has no phases: a unit of travel flips a page, then it is ignored for a quarter second.
- **`PageSwipeController.now`**: Start this clock on the first tick so a slow page or Library layout cannot skip the start of the settle.
- **`PageSwipeController.applySpring`**, at `if abs(offset) < 0.05, time > response / 2 { offset = 0 }`: Done once what is left can't be seen, and the spring has had the time to turn back.

From `ARCUI/PopoverBackgroundView.swift`, now `Features/Controls/macOS/PopoverBackgroundView.swift`.

- **`PopoverBackgroundView`**: Arc's `PopoverBackgroundView` in its translucent style with the decorative border, layered as Arc does: shadow, material, wash, content, outer rim, inner rim.
- **`PopoverBackgroundView.hairline`**, at `if isDark {`: As Arc: inset by the outer rim, its radius less its own width.
- **`PopoverMaterial`**: Arc's default `TranslucencyConfiguration`. The appearance is set here so the material agrees with the inks, which go by the app's appearance rather than the window theme's.

From `ARCUI/ShadowView.swift`, now `Features/Controls/macOS/ShadowView.swift`.

- **`ShadowView`**: After Arc's `ShadowView`: a shape's shadow at full strength, however translucent what fills the shape. SwiftUI's own would be scaled by the fill's alpha and show through it, so an opaque shape casts it and only what falls outside the shape is kept.

From `ARCUI/SidebarCellButton.swift`, now `Features/Controls/macOS/SidebarCellButton.swift`.

- **`SidebarCellButton`**: Arc's `SidebarCellButton` with its close content: two 14 × 2 pt bars, crossed for ✕ and flat for −, turning between the two with the button's spring.
- **`CellButtonStyle`**: Arc's sidebar buttons: `GrayA4` fading in under the pointer, `GrayA5` and a 0.95 spring while pressed.

### Toast views and native code

From `Toasts/ToastView.swift`, now `Features/Toasts/macOS/ToastView.swift`.

- **`ToastView`**: Arc's toast as its views draw it with `newToastBackgroundEnabled` off, which is how Arc ships: the Space theme's colour at 0.8 over a light material with a sheen, the words and key caps of its kind, and for a consumed shortcut the accessory under the card's bottom edge, half a second later. The consumed shortcut's paddings are the ones measured on Arc's, which are a point under the ones its code names.
- **`ToastView.shape`**, at `.background {`: Cast from a point inside the card and cut out under it, so it doesn't darken the see-through fill.
- **`ToastView..itemsMoved`**: As seen in Arc: the singular, for several tabs too.
- **`ToastView..splitViewFull`**: Arc's words, from its binary. As seen in Arc.
- **`ToastView..copiedInfo`**: Arc's words, from its binary; its toast has a `list.clipboard.fill` icon, not seen.
- **`ToastView..copiedQuote`**: As seen in Arc, whose toast also has a share button for its Shared Quote link.
- **`ToastView..screenshotCopied`**: As seen in Arc, whose toast also has a share button after Save.
- **`WindowTheme.Background.toastBaseColor`**: Arc's colour for a toast: the theme's own, or the mean of a gradient's base colours, worked in Display P3.
- **`View.toast`**: As Arc's toast on a page: 8 pt in from the card's top and right, coming and going on one spring, growing from a point a tenth of the way down its middle.
- **`View.windowToast`**: As Arc's toast on the window: 4 pt in from its top and right.

### Tooltip views and native code

From `OdyToolTip/OdyToolTipConfiguration.swift`, now `Features/ToolTips/macOS/OdyToolTipConfiguration.swift`.

- **`OdyToolTipConfiguration`**: Configuration for an `OdyToolTip`, following Arc's `ArcTooltipConfiguration` seam.
- **`OdyToolTipConfiguration.priority`**: Higher priority wins when nested hover targets overlap (e.g. a row's close button over its row).
- **`OdyToolTipPalette.pictureInPicture`**: Arc's picture-in-picture tooltip, which belongs to no Space, as captured from Arc: dark grey under a faint edge on a dark appearance (1.175.0), white on a light one (1.172.2).
- **`OdyToolTipPalette.space`**, at `return Self(`: Ody's keycap blends keep the Space hue visible behind the shortcut symbols.

From `OdyToolTip/OdyToolTipController.swift`, now `Features/ToolTips/macOS/OdyToolTipController.swift`.

- **`OdyToolTipController.movementThreshold`**: Ody's own: ignore sub-half-point synthetic jitter while dismissing on any real pointer movement.
- **`OdyToolTipController.observeAuxiliaryWindow`**: Popovers and floating panels have their own event window, outside the browser layout controller.
- **`OdyToolTipController.handlePointerMoved`**: Ody's own: any pointer movement dismisses a visible tooltip at once and restarts the idle wait.
- **`OdyToolTipController.dismiss`**: Dismisses any visible tooltip and cancels pending timers, without dropping hovered registrations so idling again after a transition still works once the pointer settles.
- **`OdyToolTipController.place`**: Places the bubble below-right of the pointer, flipping horizontally or vertically near the screen's edge and pinching whichever corner sits closest to the pointer.

From `OdyToolTip/OdyToolTipView.swift`, now `Features/ToolTips/macOS/OdyToolTipView.swift`.

- **`OdyToolTipView`**: Arc's tooltip bubble: a continuous asymmetric capsule pinched toward the pointer, with optional subtitle and keyboard-shortcut keycaps, rendered inside transparent shadow insets for its borderless child window.
- **`OdyToolTipAnchor`**: AppKit popovers and preview panels can host the same controls in a different window.

### Window views and native code

From `ARCUI/MovableWindowMotion.swift`, now `Features/Windows/macOS/MovableWindowMotion.swift`.

- **`MovableWindowMotion`**: How ARCUI's `MovableWindow` follows a drag, settles and opens, as read from Arc 1.178.2. The springs' responses are the ones measured in Arc: half of what its code asks for, since its display link runs two frames ahead.
- **`MovableWindowMotion.restingFrame`**: The window's frame, or the one it is on its way to.
- **`MovableWindowMotion.open`**: Grows a window with a frame of its own from 85 %, and slides one in a corner in from the side, or from above or below where another screen is beside it.
- **`MovableWindowMotion.dragMoved`**: Past the screens' edges the window moves 65 % of the way. A drag catches it on its way somewhere.
- **`MovableWindowMotion.settle`**: Into the corner it was thrown to, or inside its screen's edges. Arc keeps the throw's speed with no corner to go to as well, and its springs' clock, twice as fast as it asks for, doubles that speed.
- **`FrameSpring`**: A spring with a damping ratio of 0.9 over a frame's origin and size.

From `ARCUI/NSScreen+FullScreen.swift`, now `Features/Windows/macOS/NSScreen+FullScreen.swift`.

- **`NSScreen.hasFullscreenWindow`**: Arc's `hasFullscreenWindow`: a window of the app in full screen here, or any app's window that covers the display exactly, under the menu bar where the display has a notch. The Dock's and Notification Center's don't count.

From `WindowChrome.swift`, now `Features/Windows/macOS/WindowChrome.swift`.

- **`WindowDragRegion`**: Where the window's title bar would be. As on a title bar, a click makes the window key, a drag moves it, and a double-click does what System Settings asks of a title bar's, zooming by default.
- **`WindowDragRegion.DragView`**: Handles the mouse itself: left to the window server (`mouseDownCanMoveWindow`), the click never reaches the app, so a background window doesn't become key and its page doesn't move to it.
- **`NSWindow.performTitleBarDoubleClickAction`**: System Settings ▸ Desktop & Dock. Fill has no public API, so it zooms.

From `ARCUI/WindowContentGrabber.swift`, now `Features/Windows/macOS/WindowContentGrabber.swift`.

- **`WindowContentGrabber`**: Arc's `ARCUI.WindowContentGrabber`: an invisible strip over the top of a content. The page gets every press; a drag that began on the arrow cursor moves the window instead. Chromium hit-tests the window's content view on every mouse event, which is how the strip sees a drag the page owns.
- **`WindowContentGrabber.key`**: Arc's key; on when absent, as Arc registers it.
- **`WindowContentGrabber.DragState.committed`**: How far the pointer has gone since the window began to move.
- **`WindowContentGrabber.viewDidMoveToWindow`**: Arc removes the monitor when the grabber goes away.
- **`WindowContentGrabber.hitTest`**, at `if !canDrag(event) { dragState = .inactive }`: As Arc: the cursor is checked again on every drag event.
- **`WindowContentGrabber.mouseDown`**: Arc's grabber leaves the press to the views behind it, which zoom on a double-click; behind Ody's is SwiftUI, so it does the title bar's action itself.
- **`WindowContentGrabber.canDrag`**: As Arc: on the arrow cursor only, so text, links and fields keep their drags, and on the press also with no modifier or ⌥ alone. Ody compares only ⇧⌃⌥⌘.
- **`WindowContentGrabber.updateMonitor`**: As Arc: while the window moves, the page gets none of the drag's later events, and its mouse-up only when the pointer went 1 pt or less.
- **`View.windowContentGrabber`**: Arc's grabber frame: from the content's top edge to 60 pt below it, the bar of `barHeight` over the page left out, and short of the 14 pt the scroll bar takes. No window drag while a Peek is up, as Arc's.

From `App/WindowHoverTracker.swift`, now `Features/Windows/macOS/WindowHoverTracker.swift`.

- **`WindowHoverTracker`**: Arc's hover regions around a window, which bring a hidden sidebar out and keep it. A region counts once the pointer has stayed in it for its linger, or paused in it for 0.08 s; once the sidebar is out, being inside one is enough. Points are in the window, from its top left; `inset` is Arc's 10 pt content inset, which sizes the edges.
- **`WindowHoverTracker.Geometry.sidebarWidth`**: Arc's `ArcSidebar` region: the sidebar's width docked, 80 pt more while it floats, nothing while hidden.
- **`WindowHoverTracker.Geometry.roomAbove`**: The room above the window, up to 50 pt and never into the menu bar, where the pointer still counts.
- **`WindowHoverTracker.move`**: `point` is nil while the window isn't key, which empties every region as Arc's tracker does.
- **`WindowHoverTracker.reveals`**: `active` is whether the sidebar is out already; `allowTop` is Arc's gate on the two upper regions.

From `SharedWindowFeature/WindowInitialAnimation.swift`, now `Features/Windows/macOS/WindowInitialAnimation.swift`.

- **`WindowInitialAnimation`**: Arc's `WindowInitialAnimation`, a window's entrance. Arc's other case, `slideFromAboveScreen`, follows an update's relaunch, which Ody hasn't.
- **`NSWindow.shimmer`**: As Arc's: a white border and a band of light climb the window once, on two views over its content that go when the border is through.

From `ARCUI/WindowPosition.swift`, now `Features/Windows/macOS/WindowPosition.swift`.

- **`WindowPosition`**: ARCUI's `WindowPosition`, in the JSON its Codable writes: a corner of a screen with the window's size and the screen's index, or a frame of its own.
- **`WindowPosition.Corner.thrown`**: Arc's choice for a throw: the corner whose direction from the pointer is closest to the throw's, within 45°. Neither the speed nor the distance counts.
- **`NSScreen.movableWindowBounds`**: Where a movable window may rest: 10 pt inside the menu bar, the Dock and the screen's edges.
- **`NSScreen.largestMovableWindow`**: Arc's largest movable window: 61.7 % of the screen's width, and no taller than its bounds.

From `ARCUI/WindowStandardButtons.swift`, now `Features/Windows/macOS/WindowStandardButtons.swift`.

- **`WindowStandardButtons`**: Arc's window buttons in the sidebar's header: a set of its own from AppKit's factory, not the window's. Away from the pointer a `DimmedWindowControls` disc covers each, 12 pt across as measured, and the group is at 10% over light content, 33% over dark.
- **`WindowStandardButtons.zoomAction`**: What the green button does in place of AppKit's zoom: a Little window's moves its page out, as Arc's.
- **`WindowStandardButtons.nativeFrame`**: Fit AppKit's native disc (14 pt, or 12 pt in the older appearance) around the 12 pt cover.
- **`WindowStandardButtons.update`**, at `needsLayout = true`: On macOS 26 the buttons redraw their state in layout, not on `needsDisplay`.
- **`WindowStandardButtons.Group`**: The buttons ask their superview this before they draw their glyphs, as they ask a title bar.

### Window rules

From `SharedWindowFeature/WindowLayoutPage.swift`, now `Features/Windows/WindowLayoutPage.swift`.

- **`WindowLayoutPage`**: The pages of a window's pager, as Arc's: the Library, then one per Space and, while the Create a Space panel is open, its page at the slot the new Space will take.

### Files outside the feature folders

From `Toasts/WindowToast.swift`, which is gone.

- **`ToastType`**: Arc's `ToastType`, with the kinds Ody shows.
- **`ToastType.webContentConsumedHotkey`**: A shortcut the page consumed: its binding's ID, the shortcut, and its menu item's title at that moment.
- **`ToastType.undo`**: What was done, for the toast that says ⌘Z takes it back.
- **`ToastType.tabUnarchived`**: The restored tab and the name of the Space it went back to.
- **`ToastType.itemsMoved`**: Arc's `MoveItemsToastType.navigateToMovedTab`: the first tab moved to a Space the window doesn't show.
- **`ToastType.backgroundTabCreated`**: The new tab, and the name of its Space when the window doesn't show it.
- **`ToastType.importSucceeded`**: The end of a Safari import, as seen in Arc.
- **`ToastType.splitViewFull`**: As seen in Arc: an ⌥-click in a split that has its four panes.
- **`ToastType.screenshotCopied`**: A full page capture, with the file its Save moves.
- **`ToastType.visibilityDuration`**: Arc's five seconds, and the import's as timed there.
- **`WindowToast`**: Arc's `WindowToast`: on a page, or on the window.
- **`WindowToast.Location.contentCard`**: Ody's own: the window's content card, whatever page it shows, as Arc's toast window stays over the frame.

Return to the [feature inventory](../README.md).
