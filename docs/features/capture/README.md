# Captures

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A region capture, the portrait capture and a full-page capture follow Arc's
flow: select, then copy, save, edit or send from the action menu.

## Where it lives

- `Features/Capture/` holds `CaptureCommand`, the `CaptureSession` rule for
  when a capture is still valid, `CaptureNotice` and `CaptureFileName`. It
  also holds the region editor's rules: `CaptureMark`, `CaptureDocument` and
  `CaptureEditing`, which name no AppKit or SwiftUI type, and
  `CaptureProject`, the stored form of an editable copy.
- `Features/Capture/macOS/` holds `CaptureController`, a window's owner of
  the selection, the popover and the editor, and `CaptureLibrary`, the
  application's saved captures. `CaptureRenderer` draws the marks,
  `CaptureEditor` and its views show them. `CaptureProjectFolder` reads and
  writes an editable copy.
- A capture ends when its page stops being the one in front.

## Editing a region capture

Ody's own, modelled on the editor of CleanShot X 5.0.5. Arc's editor was not
traced for this, and Dia 1.63.0 has no comparable markup editor.

### Marks

Everything drawn in **Edit** is a mark: a placed image, rectangle, ellipse,
line, arrow, text, counter, pencil stroke, highlight, redaction or
spotlight. A mark keeps its own
geometry and style until the editor closes, so it can be clicked again after
others are drawn, then moved, resized, restyled, duplicated or deleted. Each
of those is one undo step. A click alone is none.

- A drawing tool stays armed after a mark is made. Dragging on empty canvas
  draws another, and dragging a mark of the armed kind moves it.
- **Select** picks any mark. A plain click on a mark of another kind while a
  shape tool is armed switches to Select and picks it.
- A selected mark shows its handles, which stay 16 points across at any
  zoom. Dragging one resizes from the opposite corner or end. Text resizes
  its font, and a placed image and a counter keep their proportions. A line
  and an arrow have a handle at each end, and a curved arrow a third that
  bends it.
- A counter's handles stay at least 28 points apart on screen, so a small
  badge can still be pressed and dragged between them. Beside an edge of the
  capture the handles shift inward so all four stay on the canvas, and a
  press on the badge itself always moves it. A resize moves the
  corner by as much as the pointer moves, wherever on the handle the press
  landed.
- Shift constrains a new or resized shape to a square, snaps a line or an
  arrow to 45°, draws a straight highlight and keeps a move on one axis.
  Option-drag leaves a copy behind. ⌘D duplicates and Delete removes the
  selected mark.
- ⌘C, ⌘X and ⌘V copy, cut and paste the selected mark inside the editor.
  They never touch the system clipboard, which only **Copy** in the save
  controls writes, with the flattened image.
- ⌘Z and ⇧⌘Z step through every change, a style or an effect change too.
- A mark stays inside the capture. A move stops at the edge and a resize is
  fitted to it. Only a text typed longer than the capture is wide runs past
  the edge, where it is cut.
- **Pencil** and **Highlighter** draw over other marks by default.
  **Unlock Canvas** in their controls lets a press on a stroke select it.
- A counter starts at 1 and each new one follows the highest number in the
  capture. Changing one number leaves the others.
- A pencil stroke or a highlight is simplified when the pointer lifts, within
  three quarters of a point of the drawn path. Its turns are then rounded by
  at most a quarter of its thickness, so a corner stays a corner.
- A press is tested against what is drawn: the rounded stroke, an arrow's
  head and the whole of a tapered arrow.

A press takes the first of these it finds: a handle of the selected mark, a
mark of the armed kind, then the front mark under the pointer. Redactions
are in front, then shapes, text and strokes in the order drawn, then
spotlights, then placed images. A hollow shape is picked by its line, a
spotlight by its window. The chevron beside Select lists every mark from
front to back. Picking one there selects it and keeps it selected while it
is dragged, so a covered mark can be moved out.

### Controls

The tool strip sits at the bottom left and shows the controls for the armed
tool or the selected mark beside the tools. A new mark takes the tool's last
style, which Ody keeps until it quits.

Colour, thickness and a counter's size are compact controls, as in
CleanShot's toolbar: each shows the current choice with a chevron and opens
its choices in a popover. Thickness shows a line and lists six, a counter's
size shows a dot and lists six, and colour shows the swatch and opens the
palette. Picking a choice closes the popover.

A counter's six sizes are 8, 12, 18, 25, 38 and 58 points across, measured in
the capture's own points, and a new counter starts at 25. The editor fits the
capture to the window, so a small capture and every mark on it look larger
on screen than in the saved image. A counter saved at an earlier size keeps
its geometry, and the control shows the nearest size for it.

| Mark | Controls |
| --- | --- |
| Rectangle | Colour, fill, thickness for an outline, opacity for a fill |
| Ellipse, line | Colour, thickness |
| Arrow | Colour, thickness, style: standard, double-ended, curved, tapered |
| Text | Colour, size, style: plain, boxed, outlined, rounded, monospaced, rounded boxed, monospaced boxed |
| Counter | Number, colour, size, badge: circle, outlined circle, rounded square |
| Pencil | Colour, thickness |
| Highlighter | Colour, thickness, opacity |
| Image | Opacity, original size |
| Spotlight | Shape of this window, backdrop of all |
| Redaction | Style and strength of all |

**Rectangle** and **Filled Rectangle** are two tools for one kind of mark.
Each draws its own form, and **Fill** on a selected rectangle switches it
without redrawing. A highlight multiplies its colour into the capture, so
dark text under it stays dark.

The strip wraps to a second row and then folds the drawing tools into a menu
when the window is narrow. Select, Redact and Spotlight stay visible, and
the controls scroll sideways when they are wider than the window. The strip
and the save controls move away from a selected mark's handles.

Each mark is an accessibility element with Select, Delete, Duplicate, move
and resize actions.

### Spotlight and Redact

- Every spotlight shares one backdrop, drawn once over the capture and the
  placed images and cut out by each spotlight's own window: a rectangle, a
  rounded rectangle or an ellipse. Overlapping windows do not darken twice.
  Other marks are drawn above the backdrop.
- Every redaction shares one style, **Pixelate**, **Blur** or **Black Out**,
  and one strength. Each keeps its own bounds. Redactions are drawn last,
  over everything under them, text and images included, and overlapping ones
  are filtered once.
- Pixelate and Blur are visual effects. Ody makes no claim that they cannot
  be reversed, and the style menu says to use Black Out for sensitive text.
- The first spotlight or redaction takes the last backdrop or style used.

### Output

`CaptureRenderer` draws the preview and the image that is copied, saved or
applied with the same code, at the capture's own pixel size and colour
space. Selection frames, handles and hover outlines are views and never part
of it. A redaction is computed from the full-resolution image and replaces
the pixels of its region. When a filter fails the region is black, nothing
is copied or written, and the control that was used reports the failure.

What is copied, saved to the Library or written by **Save…** is a flattened
image. **Done** and then **Edit** reopens the marks while the capture's menu
and editor are open. Closing a capture that was never saved to the Library
drops them. A capture in the Library keeps them in its
[editable copy](#editable-copies).

### Saving

The editor shows four controls at the top right of the capture. They are
views of the editor, never part of the image, and collapse to icons with the
same labels and tooltips when the window is too narrow for their titles.

- **Cancel**, or Escape, closes the editor and drops the changes made since
  it opened or since the last save from it.
- **Copy** puts the capture with its current marks on the clipboard and keeps
  the editor open.
- **Save to Library** writes the capture with its current marks to
  Library ▸ Media and keeps the editor open. The button reads
  **Update in Library** once the capture is there, and each further save
  replaces that one file. A save also keeps the marks on the capture, so a
  later Cancel does not undo what was saved.
- **Done**, Return or a click outside the capture keeps the marks and returns
  to the action menu, where **Save…** writes a file to a chosen place. A
  capture that is already in the Library is updated.

Done after a save applies the editor's current marks even when undo has
removed them all, so the Library file matches what the editor showed.

Copy and save answer in the button for two seconds and announce the result to
VoiceOver, since the page's toasts sit under the editor. A failed save shows
the system's error and changes nothing.

In the action menu a saved capture reads **Saved to Library** with **Remove**
beside it. Clicking the row removes it from the Library, and Return on an
empty search field does not. Saving and removing each show a toast.

`CapturedRegion` holds these rules: `store` updates the capture's file while
the Library still lists it and otherwise saves a new one, so a capture deleted
from Media while its menu is open is not written back by Done.

### Editable copies

Ody's own: a redaction can always be reopened and changed later. Saving a
capture to the Library stores its editable copy with it, without asking, and
no setting turns that off. The copy holds the original
screenshot, every mark and any placed image, so anyone who can open it can
take a redaction off and see what it covers. A save whose copy cannot be
written fails as a whole and leaves nothing in the Library. A capture saved
before copies existed has none and stays flattened.

The copy is a folder beside the capture's PNG, named after it with
`.editable`. It holds `project.json`, `original.png` and one PNG for each
placed image. `CaptureProject` is the versioned format: mark IDs, kinds,
points, styles, order and the shared Spotlight and Redact settings. Kinds and
styles are stored by their Swift case, so a changed title does not break a
stored copy. Undo history is not stored. The folder is plain files, not
encrypted, and is backed up wherever the Library's folder is.

- **Update in Library** and **Done** read the current PNG, write the new copy
  beside the old one, then the PNG, then swap the copy in. An update that
  cannot read the current PNG writes nothing. A failure at any later step
  leaves the copy and the PNG as they were: the new copy is discarded, and a
  failed swap puts the PNG that was read back. If that write fails too, the
  PNG and the copy can differ. A copy whose folder was deleted outside Ody is
  not written again.
- Media offers **Edit Original** and **Remove Editable Copy** on a capture
  that has a copy and on no other item. Edit Original closes the preview and
  opens the editor over the window with the original and its marks, with an
  empty undo history.
- **Remove Editable Copy**, in Media or the action menu, is how a redaction
  is made final on this Mac. It asks first, in the words
  `CaptureProjectPrompt` holds, and then deletes the folder, not through the
  Trash. The flattened PNG stays and later edits of that capture write no
  copy again. The action menu lists the row at all times and dims it while
  the capture has no copy, because the list is sized once.
- Deleting the capture, with Delete in the captures flyout or **Remove** in
  the action menu, deletes its copy first. A copy whose capture is gone and a
  write that was interrupted are deleted when the Library loads.
- Copy, **Save…**, iMessage, AirDrop, a drag and the preview read the
  flattened PNG. The copy is never on the clipboard or in a shared file.
- A copy that is missing or cannot be read says so and offers the flattened
  image as it is. Unreadable covers a newer version and any number outside
  what the editor can produce, such as a Redact strength past its slider. An
  unreadable copy is left in place.
- **Hide from Ody** leaves a capture's files where they are, its copy
  included.

### Not yet checked

The editor has not been used in a running app: pointer gestures, cursors,
keys, focus, popovers and VoiceOver are unverified. The editing rules, the
renderer, the clipboard and Library paths and the editor's layout were run
against the real code outside a window.

The compact colour, thickness and size controls, the smaller counter sizes and
a counter's spread handles were checked the same way: the editor's pointer
path, the renderer and the strip's layout ran against the real code outside
a window. Their popovers have not been opened in a running app.

The same holds for editable copies: the confirmation, the action menu's row,
Media's menu items and Edit Original from Media have not been used in a
running app. The format,
the folder, a new Library reading it, an update, removal and what is copied
were run against the real code outside a window.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Capture views and native code

From `CaptureEditor.swift`. Its drawing is now in `Features/Capture/macOS/CaptureRenderer.swift`.

- **`CaptureRenderer.bitmap`**: Compositing in the source profile keeps untouched screenshot pixels intact.

Decided with the compact controls, Ody's own:

- **`CaptureMarkStyle.badgeSizes`**: The smallest counter is 8 points across, under half of the 18 it was, and the largest stays 58. Three of the earlier sizes, 18, 25 and 58 points, are still on the list.
- **`CaptureMark.gripSpread`**: Only a counter spreads its handles. Other marks keep theirs on their corners.
- **`CaptureGesture.resizing`**: The press keeps its distance from the corner it grabbed as `pull`, so a handle drawn away from a small counter's corner does not make the counter jump to the pointer.
- **`CaptureSettingSlider.set`** and **`CaptureStyleMenu.choose`**: Main-actor callbacks, as `CaptureEditorModel` is, because SwiftUI's `Binding` takes a sendable setter.

From `CaptureLibrary.swift`, now `Features/Capture/macOS/CaptureLibrary.swift`.

- **`CaptureLibrary.components`**: Keep the page address in the library, outside the PNG that gets shared or exported.

From `CaptureViewport.swift`, now `Features/Capture/macOS/CaptureViewport.swift`.

- **`CaptureViewport.origin`**: The top-left of the visible area in fractions of the original image, independent of window size.
- **`CaptureViewport.pinchScale`**: A pinch past fit briefly reveals the white canvas, as in Arc's editor.
- **`CaptureViewportGestures.GestureView.viewDidMoveToWindow`**, at `monitor = NSEvent.addLocalMonitorForEvents(matching: [.magnify, .smartMagnify, .scro …`: The canvas keeps mouse drags and the inline text field keeps focus while zooming.
- **`CaptureViewportGestures.GestureView.location`**, at `guard NSWindow.windowNumber(at: location, belowWindowWithWindowNumber: 0) == window. …`: AppKit reports windowless scroll events in screen coordinates.

From `FullPageCapture.swift`, which is gone. Its members are in `Features/Capture/macOS/FullPageCapture.swift`, `Features/Capture/CaptureFileName.swift`.

- **`WindowModel`**: As Arc's full page capture, as seen there: no overlay or editor and nothing in the Library. A JPEG in the temporary folder under the page's title, the same on the clipboard, and a toast whose Save moves the file to the profile's downloads and shows it in Finder. The name is one the downloads don't have yet, so a second capture before a Save replaces the first.
- **`WindowModel.progress`**: Arc's toast for a capture that takes more than half a second.
- **`WindowModel.unusedName`**: Arc's name for a capture whose own is taken: the time and the day after it, as `· 8.59pm · 12-17`, then a count.

Decided after the move, Ody's own, as Arc's handling of these failures was not
seen:

- **`CaptureController.captureFullPage`**: A page whose capture comes back empty shows "Couldn’t capture this page". Core answers an empty capture when the GPU process is gone or reports no texture size ([patch 0055](https://github.com/odybrowser/ody/blob/main/chromium/patches/README.md) answers 0 without a GPU host, and Core runs the dropped reply with 0), so the progress toast always ends.
- **`CaptureController.fullPage`**: The copy and the temporary file are two outcomes. The JPEG is kept in memory only when the temporary file could not be written, so Save still has something to write. A copy that fails shows "Couldn’t Copy Screenshot" with the same Save, since the capture is still held.
- **`CaptureController.saveFullPage`**: A Save that fails keeps the file, leaves the clipboard alone and shows "Couldn’t Save Screenshot" with the system's reason and a Retry that runs the same Save.

From `PortraitCapture.swift`, which is gone. Its members are in `Features/Capture/macOS/PortraitCapture.swift`, `Features/Capture/macOS/PortraitCaptureEditor.swift`, `Features/Capture/macOS/PortraitCaptureController.swift`, `Features/Capture/macOS/PortraitCaptureButton.swift`.

- **`PortraitCapture.aspect`**: Keep every viewport pixel when adding Ody's frame.

Return to the [feature inventory](../README.md).
