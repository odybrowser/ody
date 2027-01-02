# Captures

Ody implementation notes. The [UI architecture](../../architecture/ui/README.mdx)
shows where the stores, window owners and native views fit together.

A region capture, the portrait capture and a full-page capture follow Arc's
flow: select, then copy, save, edit or send from the action menu.

## Where it lives

- `Features/Capture/` holds `CaptureCommand`, the `CaptureSession` rule for
  when a capture is still valid, `CaptureNotice` and `CaptureFileName`.
- `Features/Capture/macOS/` holds `CaptureController`, a window's owner of
  the selection, the popover and the editor, and `CaptureLibrary`, the
  application's saved captures.
- A capture ends when its page stops being the one in front.

## Saving an edited region capture

Ody's own. Arc's editor was not traced for this, and Dia 1.63.0 has no
comparable markup editor.

The editor shows four controls at the top right of the capture, apart from the
drawing tools at the bottom left. They are views of the editor, never part of
the image, and collapse to icons with the same labels and tooltips when the
window is too narrow for their titles.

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
removed them all, so the Library file matches what the editor showed. A
mark's colour palette moves below the controls when it would cover them.

Copy and save answer in the button for two seconds and announce the result to
VoiceOver, since the page's toasts sit under the editor. A failed save shows
the system's error and changes nothing.

In the action menu a saved capture reads **Saved to Library** with **Remove**
beside it. Clicking the row removes it from the Library, and Return on an
empty search field does not. Saving and removing each show a toast.

`CapturedRegion` holds these rules: `store` updates the capture's file while
the Library still lists it and otherwise saves a new one, so a capture deleted
from Media while its menu is open is not written back by Done.

The controls and the menu row have not been looked at or clicked in a running
app. The image, clipboard and Library paths were run against the real code
outside a window.

## Decisions that moved with their members

Kept from the files briefs 25–38 moved, split or rewrote, where they stood as comments.
Members that moved are named where they are now. The
[feature owners](../feature-owners/README.md) note says who owns each feature.

### Capture views and native code

From `CaptureEditor.swift`, now `Features/Capture/macOS/CaptureAnnotation.swift`.

- **`AnnotatedCapture.composite`**, at `context.draw(original, in: CGRect(origin: .zero, size: size))`: Compositing the overlay in the source profile keeps untouched screenshot pixels intact.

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
