import AppKit

@MainActor
final class UpdaterStatusController: NSWindowController, NSWindowDelegate {
    var onClose: (() -> Void)?
    private let contentView = UpdaterStatusView()

    init(statusTextFieldText: String) {
        let window = UpdaterWindow(contentRect: NSRect(x: 0, y: 0, width: 270, height: 334))
        window.hidesOnDeactivate = true
        window.contentView = contentView
        super.init(window: window)
        window.delegate = self
        self.statusTextFieldText = statusTextFieldText
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    var statusTextFieldText: String {
        get { contentView.statusTextField.stringValue }
        set { contentView.statusTextField.stringValue = newValue }
    }

    var buttonEnabled: Bool {
        get { contentView.actionButton.isEnabled }
        set { contentView.actionButton.isEnabled = newValue }
    }

    var progress: (value: Double, max: Double)? {
        get { contentView.progress }
        set { contentView.progress = newValue }
    }

    func setButton(_ title: String, action: @escaping () -> Void) {
        contentView.actionButton.title = title
        contentView.actionButton.onClick = action
    }

    func present() {
        guard let window, !window.isVisible else { return }
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        onClose?()
        onClose = nil
    }
}

@MainActor
final class UpdaterWindow: NSWindow {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered,
            defer: false)
        isOpaque = false
        isReleasedWhenClosed = false
        level = .floating
        collectionBehavior = .fullScreenAuxiliary
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
    }
}
