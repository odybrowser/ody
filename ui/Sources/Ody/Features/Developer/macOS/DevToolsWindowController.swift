import AppKit
import ODK
import Observation
import OdyApplication

@MainActor
final class DevToolsWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation {
    private static var windows: [UUID: DevToolsWindowController] = [:]
    static var openPages: [UUID] { Array(windows.keys) }
    private static let frameName = "\(Bundle.main.bundleIdentifier ?? "Ody").devToolsWindowAutosaveFrame"

    private let page: any Page
    private var isClosedByParent = false

    static func follow(_ page: any Page) {
        withObservationTracking {
            update(page)
        } onChange: { [followed = FollowedPage(page)] in
            Task { @MainActor in
                if let page = followed.page { follow(page) }
            }
        }
    }

    static func pageClosed(_ pageID: UUID) {
        windows[pageID]?.closeByParent()
    }

    private static func update(_ page: any Page) {
        guard page.devTools.display == .undocked, let view = page.devTools.view else { return pageClosed(page.id) }
        let controller = windows[page.id] ?? DevToolsWindowController(page: page)
        windows[page.id] = controller
        controller.show(view)
    }

    private init(page: any Page) {
        self.page = page
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1, height: 1),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered,
            defer: false)
        window.isOpaque = false
        window.collectionBehavior = .fullScreenAuxiliary
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.title = "Developer Tools"
        window.isReleasedWhenClosed = false
        if !window.setFrameUsingName(Self.frameName) {
            window.center()
            let top = window.frame.maxY
            window.setFrame(NSRect(x: window.frame.minX, y: top - 544, width: 512, height: 544), display: false)
        }
        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) { fatalError() }

    private func show(_ view: NSView) {
        guard let window, let content = window.contentView else { return }
        if view.superview !== content {
            view.removeFromSuperview()
            view.translatesAutoresizingMaskIntoConstraints = true
            view.frame = content.convert(window.contentLayoutRect, from: nil)
            view.autoresizingMask = [.width, .height]
            content.addSubview(view)
        }
        guard !window.isVisible else { return }
        showWindow(nil)
        page.devTools.focus()
    }

    private func closeByParent() {
        isClosedByParent = true
        close()
    }

    @objc func performWindowCommand(_ sender: NSMenuItem) {
        if sender.windowCommand == .developer(.toggleTools) { page.devTools.setOpen(false) }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        item.action != #selector(performWindowCommand(_:)) || item.windowCommand == .developer(.toggleTools)
    }

    func windowDidMove(_ notification: Notification) { window?.saveFrame(usingName: Self.frameName) }
    func windowDidResize(_ notification: Notification) { window?.saveFrame(usingName: Self.frameName) }

    func windowWillClose(_ notification: Notification) {
        Self.windows[page.id] = nil
        if !isClosedByParent { page.devTools.setOpen(false) }
    }
}

final class FollowedPage: @unchecked Sendable {
    weak var page: (any Page)?

    init(_ page: any Page) { self.page = page }
}
