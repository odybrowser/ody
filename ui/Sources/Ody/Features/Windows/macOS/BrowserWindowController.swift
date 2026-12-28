import AppKit
import ODK
import OdyApplication
import OdyIdentity
import OdySwitcher
import SwiftUI

@MainActor
final class BrowserWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation,
    WindowCommandResponder
{
    private static let frameName = "\(Bundle.main.bundleIdentifier ?? "Ody").mainWindowAutosaveFrame"

    let scope: WindowScope
    let layout: WindowLayoutController?
    let surfaces = WindowSurfaces()
    private let didClose: (BrowserWindowController) -> Void
    private var asking = false
    private(set) var isClosing = false
    private var viewTimer: Task<Void, Never>?
    private let windowButtons: [NSButton]
    private var little: LittleWindowPresenter?

    var features: WindowFeatures { scope.features }

    init(scope: WindowScope, didClose: @escaping (BrowserWindowController) -> Void) {
        self.scope = scope
        self.didClose = didClose
        let isLittle = scope.kind == .little
        layout =
            isLittle
            ? nil
            : WindowLayoutController(host: scope) { [scope] in AnyView(BrowserWindowView(scope: scope, layout: $0)) }
        let window: NSWindow =
            isLittle
            ? LittleBrowserWindow()
            : NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        if !isLittle { window.contentMinSize = NSSize(width: 640, height: 320) }
        window.identifier = NSUserInterfaceItemIdentifier(scope.id.rawValue.uuidString)
        window.restorationClass = ApplicationDelegate.self
        window.isRestorable = scope.kind != .incognito
        windowButtons = [.closeButton, .miniaturizeButton, .zoomButton].compactMap(window.standardWindowButton)
        windowButtons.forEach { $0.isHidden = true }
        super.init(window: window)
        let content = isLittle ? LittleWindowViewController(scope: scope) : nil
        window.contentViewController = layout ?? content
        if !isLittle { window.setContentSize(NSSize(width: 1100, height: 760)) }
        window.delegate = self
        if let little = window as? LittleBrowserWindow, let content {
            content.loadViewIfNeeded()
            self.little = LittleWindowPresenter(
                window: little, card: content.card, little: scope.features.little,
                session: { [weak scope] in scope?.little?.session },
                isPresented: { [weak scope] in scope?.little?.isPresented == true })
        }
        scope.bringToFront = { [weak window, weak little] in
            if isLittle { little?.show(isNew: false) } else { window?.makeKeyAndOrderFront(nil) }
        }
        scope.window = window
        if !isLittle { scope.features.undo.target = WindowUndoRegistrar(window.undoManager) }
        scope.features.layout.revealCurrentTab = { [weak layout] in layout?.revealCurrentTab() }
        scope.features.layout.toggleSidebar = { [weak layout] in layout?.toggleSidebar() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func open(
        cascadingFrom previous: NSWindow?, littleFrame: NSRect? = nil, initialAnimation: WindowInitialAnimation? = nil
    ) {
        guard let window else { return }
        scope.app.engine.attachWindow(window, id: scope.id.rawValue)
        scope.open()
        if let little, let littleFrame {
            little.open(at: littleFrame)
        } else if let from = previous?.frame ?? (window.setFrameUsingName(Self.frameName) ? window.frame : nil) {
            window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: from.minX, y: from.maxY)))
        } else {
            window.center()
        }
        if little == nil { window.makeKeyAndOrderFront(nil) }
        if case .shimmer = initialAnimation { DispatchQueue.main.async { window.shimmer() } }
        surfaces.observe(self)
        viewTimer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard let self, !Task.isCancelled else { return }
                guard self.window?.occlusionState.contains(.visible) == true, !scope.library.showsArchive else {
                    continue
                }
                scope.selection.presented.forEach(scope.switching.markViewed)
            }
        }
    }

    func window(_ window: NSWindow, willEncodeRestorableState state: NSCoder) {
        state.encode(scope.kind == .little, forKey: WindowRestorationKeys.isLittle)
        state.encode(window.isMiniaturized, forKey: WindowRestorationKeys.isMiniaturized)
        state.encode(window.styleMask.contains(.fullScreen), forKey: WindowRestorationKeys.isFullscreen)
    }

    func windowDidMove(_ notification: Notification) { little?.saveFrame() }
    func windowDidEndLiveResize(_ notification: Notification) { little?.saveFrame() }

    func windowDidEnterFullScreen(_ notification: Notification) {
        windowButtons.forEach { $0.isHidden = false }
        window?.invalidateRestorableState()
    }
    func windowWillExitFullScreen(_ notification: Notification) { windowButtons.forEach { $0.isHidden = true } }
    func windowDidExitFullScreen(_ notification: Notification) { window?.invalidateRestorableState() }

    func windowDidBecomeKey(_ notification: Notification) {
        scope.noteFocusedSpace()
        scope.app.liveFolders.refresh(in: scope.selection.shownSpace)
        features.little.updateDestination()
        scope.switching.showAwaited()
        if features.capture.holdsResult { return }
        let devTools = scope.pages.shown?.devTools.view
        if let devTools, (window?.firstResponder as? NSView)?.isDescendant(of: devTools) == true { return }
        let field = ((window?.firstResponder as? NSText)?.delegate as AnyObject?) as? NSTextField
        if field is FindInPageTextField || field is InlineRenameTextField { return }
        features.focus.request(.windowBecameKey)
    }

    func windowDidResignKey(_ notification: Notification) {
        features.capture.windowResignedKey()
        if scope.little?.isPresented == false, !isClosing { scope.closeUnasked() }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !asking else { return false }
        asking = true
        scope.beginClose()
        Task {
            let leaves = await scope.app.runtime.askToLeave(scope.id)
            asking = false
            guard !isClosing else { return }
            if leaves { sender.close() } else { scope.cancelClose() }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        isClosing = true
        features.capture.cancel()
        viewTimer?.cancel()
        features.switcher.dismiss()
        surfaces.end()
        layout?.end()
        if let window, scope.kind != .little, !window.styleMask.contains(.fullScreen) {
            window.saveFrame(usingName: Self.frameName)
        }
        scope.close()
        didClose(self)
        scope.afterClose?()
    }

    @objc func performWindowCommand(_ sender: NSMenuItem) {
        if let command = sender.windowCommand { features.commands.perform(command) }
    }

    @objc func performFindCommand(_ sender: NSMenuItem) { performWindowCommand(sender) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard let command = item.windowCommand else {
            return item.action != #selector(performWindowCommand(_:))
                && item.action != #selector(performFindCommand(_:))
        }
        return item.apply(features.commands.state(of: command)) && allowsNatively(command, from: item)
    }

    private func allowsNatively(_ command: WindowCommand, from item: NSMenuItem) -> Bool {
        switch command {
        case .peek(.exit): !(window?.firstResponder is NSText) && window?.attachedSheet == nil
        case .navigation(.back), .navigation(.forward):
            !(["goBack_Alternate", "goForward_Alternate"].contains((item as? KeyBindableMenuItem)?.arcKeyBindingID)
                && window?.firstResponder is NSText)
        case .find(.next), .find(.previous): !firstResponderEditsText
        default: true
        }
    }

    private var firstResponderEditsText: Bool {
        var view = window?.firstResponder as? NSView
        while let current = view {
            if let text = current as? NSTextView, text.isEditable { return true }
            if let field = current as? NSTextField, field.isEditable { return true }
            view = current.superview
        }
        return false
    }
}
