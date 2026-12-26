import AppKit
import SwiftUI

final class LittleBrowserWindow: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(origin: .zero, size: LittleBrowserFrame.barSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        hidesOnDeactivate = false
        isFloatingPanel = false
        becomesKeyOnlyIfNeeded = false
        isExcludedFromWindowsMenu = false
        collectionBehavior = .managed
        isMovableByWindowBackground = false
    }

    var onCancel: () -> Void = {}
    var dismiss: ((@escaping () -> Void) -> Void)?
    private var isDismissing = false

    override func close() {
        guard !isDismissing else { return }
        guard let dismiss else { return super.close() }
        isDismissing = true
        dismiss { [weak self] in
            self?.dismiss = nil
            self?.isDismissing = false
            self?.orderOut(nil)
            self?.close()
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    var coversScreen = false

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        coversScreen ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }

    func show(on screen: NSScreen?, isNew: Bool) {
        let overFullScreen =
            (screen ?? .main)?.hasFullscreenWindow == true && (isNew || !styleMask.contains(.fullScreen))
        if overFullScreen, !isNew { orderOut(nil) }
        setActivates(!overFullScreen)
        collectionBehavior.insert(.moveToActiveSpace)
        if isNew, !overFullScreen { Task { NSApp.activate(ignoringOtherApps: true) } }
        makeKeyAndOrderFront(nil)
        if !isNew, !overFullScreen { Task { NSApp.activate(ignoringOtherApps: true) } }
    }

    private func setActivates(_ activates: Bool) {
        var (mask, behavior) = (styleMask, collectionBehavior)
        if activates {
            mask.remove(.nonactivatingPanel)
            behavior.remove(.fullScreenAuxiliary)
            behavior.insert(.fullScreenPrimary)
        } else {
            mask.insert(.nonactivatingPanel)
            behavior.remove(.fullScreenPrimary)
            behavior.insert(.fullScreenAuxiliary)
        }
        if mask != styleMask { styleMask = mask }
        collectionBehavior = behavior
    }

    override func makeKey() {
        level = .mainMenu
        super.makeKey()
        Task { [weak self] in
            self?.level = .normal
            self?.collectionBehavior.remove(.moveToActiveSpace)
        }
    }

    override func toggleFullScreen(_ sender: Any?) {
        if !styleMask.contains(.fullScreen) { setActivates(true) }
        super.toggleFullScreen(sender)
    }

    override func cancelOperation(_ sender: Any?) { onCancel() }
}
