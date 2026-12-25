import AppKit
import SwiftUI

@MainActor
final class WindowPreviewPanel {
    private var panel: PreviewPanel?
    private var resizing: NSObjectProtocol?

    func show(over parent: NSWindow, onClose: @escaping () -> Void, @ViewBuilder content makeContent: () -> some View) {
        guard panel == nil else { return }
        let panel = PreviewPanel(
            contentRect: parent.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.onCloseKey = onClose
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        let content = NSHostingView(rootView: makeContent())
        content.wantsLayer = true
        content.layer?.cornerRadius = Self.cornerRadius
        content.layer?.masksToBounds = true
        panel.contentView = content
        panel.setFrame(parent.frame, display: false)
        parent.addChildWindow(panel, ordered: .above)
        panel.makeKey()
        resizing = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: parent, queue: .main
        ) { [weak panel, weak parent] _ in
            MainActor.assumeIsolated {
                if let parent { panel?.setFrame(parent.frame, display: true) }
            }
        }
        self.panel = panel
    }

    func close() {
        guard let panel else { return }
        self.panel = nil
        if let resizing { NotificationCenter.default.removeObserver(resizing) }
        resizing = nil
        let parent = panel.parent
        parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        parent?.makeKey()
    }

    private static let cornerRadius: CGFloat = 16

    private final class PreviewPanel: NSWindow {
        var onCloseKey: () -> Void = {}

        override var canBecomeKey: Bool { true }
        override var canBecomeMain: Bool { false }

        override func performClose(_ sender: Any?) {
            parent?.performClose(sender)
        }

        override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
            item.action == #selector(performClose(_:)) ? parent != nil : super.validateUserInterfaceItem(item)
        }

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
                event.charactersIgnoringModifiers == "w"
            else { return super.performKeyEquivalent(with: event) }
            onCloseKey()
            return true
        }
    }
}
