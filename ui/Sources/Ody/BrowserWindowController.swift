import AppKit
import ODK
import OdyApplication
import OdyDomain
import SwiftUI

@MainActor
final class BrowserWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation {
    private static let frameName = "\(Bundle.main.bundleIdentifier ?? "Ody").mainWindowAutosaveFrame"

    let model: WindowModel
    private let layout: WindowLayoutController?
    private let engine: any BrowserApplication
    private let store: SidebarStore
    private let didClose: (BrowserWindowController) -> Void
    private var asking = false
    private var isClosing = false
    private let filePreview = WindowPreviewPanel()
    private let extensionPopup = ExtensionPopupWindow()
    private var switcher: (requestedAt: Date, controller: SwitcherWindowController)?
    private var fullscreenPage: FullscreenPage?
    private var webDialog: WebDialogWindowController?
    private var viewTimer: Task<Void, Never>?
    private var isPlacingLittleWindow = false
    private let windowButtons: [NSButton]
    private var littleLayout: ModalWindowLayoutController?
    private let littleMoveMenu = LittleBrowserMoveMenuWindowController()

    init(
        id: UUID, style: WindowStyle, engine: any BrowserApplication, store: SidebarStore,
        downloads: DownloadsController, downloadEvents: EngineDownloadEvents, pictureInPicture: PictureInPicture,
        softwareUpdate: SoftwareUpdate, spaceID: UUID, archive: WindowArchive? = nil,
        restoring record: WindowRecord? = nil, didClose: @escaping (BrowserWindowController) -> Void
    ) {
        self.engine = engine
        self.store = store
        self.didClose = didClose
        model = WindowModel(
            id: id, style: style, engine: engine, store: store, downloads: downloads,
            downloadEvents: downloadEvents, pictureInPicture: pictureInPicture, softwareUpdate: softwareUpdate,
            spaceID: spaceID, archive: archive)
        if let record { model.restore(record) }
        let isLittle = model.isLittle
        layout = isLittle ? nil : WindowLayoutController(model: model)
        let window: NSWindow =
            isLittle
            ? LittleBrowserWindow()
            : NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        if !isLittle { window.contentMinSize = NSSize(width: 640, height: 320) }
        window.identifier = NSUserInterfaceItemIdentifier(id.uuidString)
        window.restorationClass = ApplicationDelegate.self
        window.isRestorable = model.sidebarContext != .incognito
        windowButtons = [.closeButton, .miniaturizeButton, .zoomButton].compactMap(window.standardWindowButton)
        windowButtons.forEach { $0.isHidden = true }
        super.init(window: window)
        window.contentViewController = layout ?? LittleWindowViewController(model: model)
        if !isLittle { window.setContentSize(NSSize(width: 1100, height: 760)) }
        window.delegate = self
        if let little = window as? LittleBrowserWindow,
            let content = little.contentViewController as? LittleWindowViewController
        {
            little.onCancel = { [weak model] in model?.little?.showsMoveMenu = false }
            little.dismiss = { [weak self] finish in
                if let self { dismissLittleWindow(finish) } else { finish() }
            }
            content.loadViewIfNeeded()
            littleLayout = ModalWindowLayoutController(window: little, card: content.card)
        }
        model.bringToFront = { [weak window, weak model] in
            if let little = window as? LittleBrowserWindow {
                little.show(on: model?.little?.session.screen, isNew: false)
            } else {
                window?.makeKeyAndOrderFront(nil)
            }
        }
        model.window = window
        model.undoManager = ArcUndoManager(window.undoManager) { [weak model] in model?.perform($0) }
        model.features.undo.target = WindowUndoRegistrar(window.undoManager)
        model.features.layout.revealCurrentTab = { [weak layout] in layout?.revealCurrentTab() }
        model.features.layout.toggleSidebar = { [weak layout] in layout?.toggleSidebar() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func open(
        cascadingFrom previous: NSWindow?, littleFrame: NSRect? = nil, initialAnimation: WindowInitialAnimation? = nil
    ) {
        guard let window else { return }
        engine.attachWindow(window, id: model.id)
        store.addWindow(model)
        model.ensureBrowsersCreated()
        var presentation: (source: NSPoint, frame: NSRect)?
        if let littleFrame {
            if case .center(let source) = model.little?.session.preferredFrame.anchor, let littleLayout {
                isPlacingLittleWindow = true
                littleLayout.apply(.screen(contentRect: littleFrame))
                presentation = (source, littleFrame)
            } else {
                placeLittleWindow(at: littleFrame)
            }
            observeLittlePresentation()
        } else if let from = previous?.frame ?? (window.setFrameUsingName(Self.frameName) ? window.frame : nil) {
            window.setFrameTopLeftPoint(window.cascadeTopLeft(from: NSPoint(x: from.minX, y: from.maxY)))
        } else {
            window.center()
        }
        if let little = window as? LittleBrowserWindow {
            little.show(on: model.little?.session.screen, isNew: true)
        } else {
            window.makeKeyAndOrderFront(nil)
        }
        if case .shimmer = initialAnimation { DispatchQueue.main.async { window.shimmer() } }
        if let presentation, let littleLayout {
            littleLayout.apply(.screen(contentRect: presentation.frame))
            littleLayout.present(from: presentation.source) { [weak self] in
                littleLayout.apply(.intrinsic(rect: presentation.frame))
                littleLayout.endTransition()
                self?.isPlacingLittleWindow = false
            }
        }
        observeTitle()
        observeFilePreview()
        observeLittleMoveMenu()
        observeExtensionPopup()
        observeSwitcher()
        observeWebDialog()
        observeFullscreenPage()
        viewTimer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard let self, !Task.isCancelled else { return }
                if self.window?.occlusionState.contains(.visible) == true { model.markShownViewed() }
            }
        }
    }

    private func placeLittleWindow(at frame: NSRect) {
        isPlacingLittleWindow = true
        window?.setFrame(frame, display: true)
        isPlacingLittleWindow = false
    }

    private func observeLittlePresentation() {
        let presented = withObservationTracking {
            model.little?.isPresented == true
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeLittlePresentation() }
        }
        guard let window, presented, window.minSize != LittleBrowserFrame.minSize else { return }
        if window.frame.size == LittleBrowserFrame.barSize {
            placeLittleWindow(at: LittleBrowserFrame.page(growingFrom: window.frame, on: window.screen))
        }
        window.minSize = LittleBrowserFrame.minSize
        Task { [weak model] in
            try? await Task.sleep(for: .seconds(0.3))
            model?.showLittleTipIfDue()
        }
    }

    private func dismissLittleWindow(_ finish: @escaping () -> Void) {
        guard let window, let littleLayout, window.isVisible, !window.isMiniaturized,
            !window.styleMask.contains(.fullScreen)
        else { return finish() }
        if window.isKeyWindow {
            window.level = .floating
            (window as? NSPanel)?.isFloatingPanel = true
        }
        guard case .center(let source) = model.little?.session.preferredFrame.anchor else { return finish() }
        isPlacingLittleWindow = true
        if !littleLayout.isScreenSized { littleLayout.apply(.screen(contentRect: window.frame)) }
        littleLayout.dismiss(to: source, completion: finish)
    }

    private func saveLittleFrame() {
        guard let window, model.little?.isPresented == true, !isPlacingLittleWindow,
            !window.styleMask.contains(.fullScreen)
        else { return }
        LittleBrowserFrame.save(window.frame)
    }

    static let isLittleArcKey = "isLittleArc"
    static let isMiniaturizedKey = "isMiniaturized"
    static let isFullscreenKey = "isFullscreen"

    func window(_ window: NSWindow, willEncodeRestorableState state: NSCoder) {
        state.encode(model.isLittle, forKey: Self.isLittleArcKey)
        state.encode(window.isMiniaturized, forKey: Self.isMiniaturizedKey)
        state.encode(window.styleMask.contains(.fullScreen), forKey: Self.isFullscreenKey)
    }

    func windowDidMove(_ notification: Notification) { saveLittleFrame() }
    func windowDidEndLiveResize(_ notification: Notification) { saveLittleFrame() }

    private func observeFilePreview() {
        let shown = withObservationTracking {
            model.libraryModel.isPreviewing
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeFilePreview() }
        }
        guard let window else { return }
        if shown {
            let library = model.libraryModel
            filePreview.show(over: window, onClose: { library.perform(.closePreview) }) {
                PreviewContent(library: library)
            }
        } else {
            filePreview.close()
        }
    }

    private func observeLittleMoveMenu() {
        let shown = withObservationTracking {
            model.little?.showsMoveMenu == true
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeLittleMoveMenu() }
        }
        guard let window else { return }
        if shown { littleMoveMenu.show(over: window, model: model) } else { littleMoveMenu.close() }
    }

    private func observeExtensionPopup() {
        let popup = withObservationTracking {
            _ = model.extensionPopup?.size
            return model.extensionPopup
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeExtensionPopup() }
        }
        guard let window, let popup else { return extensionPopup.close() }
        extensionPopup.show(popup, over: window) { [weak self] in self?.model.closeExtensionPopup() }
    }

    private func observeSwitcher() {
        let requestedAt = withObservationTracking {
            model.features.switcher.switcher?.requestedAt
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeSwitcher() }
        }
        guard switcher?.requestedAt != requestedAt else { return }
        switcher?.controller.close()
        switcher = nil
        guard let window, let requestedAt else { return }
        let controller = SwitcherWindowController(
            controller: model.features.switcher, cards: model.features.switcherCards, requestedAt: requestedAt,
            parent: window)
        switcher = (requestedAt, controller)
        controller.beginObservingEvents()
    }

    private func observeFullscreenPage() {
        let (page, origin, presentingControls) = withObservationTracking {
            let page = model.frontPage
            return (
                page, page?.fullscreenOrigin,
                model.features.commandBar.bar != nil || model.dialog != nil
                    || model.permissionRequest != nil || model.extensionRequest != nil
            )
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeFullscreenPage() }
        }
        if let current = fullscreenPage, current.page.id != page?.id || origin == nil || presentingControls {
            fullscreenPage = nil
            current.dismiss(refocus: current.page.id == page?.id && !presentingControls)
            if current.page.id != page?.id { current.page.exitFullscreen() }
        }
        guard !isClosing, let page, let origin, let content = window?.contentView else { return }
        if presentingControls { return page.exitFullscreen() }
        if let fullscreenPage {
            fullscreenPage.showHint(for: origin)
        } else {
            fullscreenPage = FullscreenPage(
                page: page, in: content, origin: origin, window: model.windowID, ledger: model.pageHosts.ledger,
                focus: model.focus)
            if fullscreenPage == nil { page.exitFullscreen() }
        }
    }

    private func observeWebDialog() {
        let dialog = withObservationTracking {
            model.webDialog
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeWebDialog() }
        }
        guard webDialog?.dialog !== dialog else { return }
        webDialog?.end()
        webDialog = nil
        guard let window, let dialog else { return }
        let controller = WebDialogWindowController(dialog: dialog)
        webDialog = controller
        controller.begin(on: window)
    }

    private func observeTitle() {
        let title = withObservationTracking {
            _ = model.peek
            return model.selectedTab.map(model.title(for:)) ?? ""
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeTitle() }
        }
        if let window, model.isLittle {
            window.title = title.isEmpty ? "Little Ody" : title
            if !title.isEmpty { NSApp.changeWindowsItem(window, title: "Little Ody — \(title)", filename: false) }
        } else {
            window?.title = model.peek != nil ? model.space?.name ?? "Ody" : title.isEmpty ? "Ody" : title
        }
    }

    func windowDidEnterFullScreen(_ notification: Notification) {
        windowButtons.forEach { $0.isHidden = false }
        window?.invalidateRestorableState()
    }
    func windowWillExitFullScreen(_ notification: Notification) { windowButtons.forEach { $0.isHidden = true } }
    func windowDidExitFullScreen(_ notification: Notification) { window?.invalidateRestorableState() }

    func windowDidBecomeKey(_ notification: Notification) {
        model.noteFocusedSpace()
        model.refreshLiveFolders()
        model.updateLittleDestination()
        model.showSelected()
        if model.regionCapture.hasResult { return }
        let devTools = model.page?.devTools.view
        if let devTools, (window?.firstResponder as? NSView)?.isDescendant(of: devTools) == true { return }
        let field = ((window?.firstResponder as? NSText)?.delegate as AnyObject?) as? NSTextField
        if field is FindInPageTextField || field is InlineRenameTextField { return }
        model.focus.request(.windowBecameKey)
    }

    func windowDidResignKey(_ notification: Notification) {
        model.regionCapture.windowResignedKey()
        if model.little?.isPresented == false, !isClosing { window?.close() }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard !asking else { return false }
        asking = true
        model.beginClose()
        Task {
            let leaves = await store.runtime.askToLeave(model.windowID)
            asking = false
            guard !isClosing else { return }
            if leaves { sender.close() } else { model.cancelClose() }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        isClosing = true
        model.portraitCapture.cancel()
        model.regionCapture.cancel()
        fullscreenPage?.dismiss(refocus: false)
        fullscreenPage = nil
        viewTimer?.cancel()
        model.features.switcher.dismiss()
        switcher?.controller.close()
        filePreview.close()
        littleMoveMenu.close()
        extensionPopup.close()
        webDialog?.end()
        if let window, !model.isLittle, !window.styleMask.contains(.fullScreen) {
            window.saveFrame(usingName: Self.frameName)
        }
        model.dropAll()
        store.removeWindow(model)
        didClose(self)
        model.afterClose?()
    }

    @objc func performWindowCommand(_ sender: NSMenuItem) {
        if let command = sender.windowCommand { model.features.commands.perform(command) }
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard let command = item.windowCommand else { return item.action != #selector(performWindowCommand(_:)) }
        return item.apply(model.features.commands.state(of: command)) && allowsNatively(command, from: item)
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
