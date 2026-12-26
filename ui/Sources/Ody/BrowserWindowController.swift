import AppKit
import ODK
import OdyApplication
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
    private var modalItemSwitcher: (state: ModalItemSwitcher, controller: ModalItemSwitcherWindowController)?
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
        observeModalItemSwitcher()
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

    private func observeModalItemSwitcher() {
        let switcher = withObservationTracking {
            model.modalItemSwitcher
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeModalItemSwitcher() }
        }
        guard modalItemSwitcher?.state !== switcher else { return }
        modalItemSwitcher?.controller.close()
        modalItemSwitcher = nil
        guard let window, let switcher else { return }
        let controller = ModalItemSwitcherWindowController(model: model, switcher: switcher, parent: window)
        modalItemSwitcher = (switcher, controller)
        controller.beginObservingEvents()
    }

    private func observeFullscreenPage() {
        let (page, origin, presentingControls) = withObservationTracking {
            let page = model.frontPage
            return (
                page, page?.fullscreenOrigin,
                model.commandBar != nil || model.dialog != nil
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
        model.dismissModalItemSwitcher()
        modalItemSwitcher?.controller.close()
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

    @objc func goBack(_ sender: Any?) { model.goBack(model.frontPage) }
    @objc func goForward(_ sender: Any?) { model.frontPage?.goForward() }
    @objc func reload(_ sender: Any?) { model.frontPage?.reload() }
    @objc func forceReload(_ sender: Any?) { model.frontPage?.reloadBypassingCache() }
    @objc func clearCacheAndRefresh(_ sender: Any?) { model.frontPage?.reloadBypassingCache() }
    @objc func clearCookiesAndRefresh(_ sender: Any?) { model.frontPage?.clearCookiesAndRefreshPage() }
    @objc func stopLoading(_ sender: Any?) { model.frontPage?.stopLoading() }
    @objc func resetZoom(_ sender: Any?) { model.zoom(.reset) }
    @objc func zoomIn(_ sender: Any?) { model.zoom(.in) }
    @objc func zoomOut(_ sender: Any?) { model.zoom(.out) }
    @objc func capturePage(_ sender: Any?) {
        if let page = model.frontPage { model.startRegionCapture(on: page) }
    }

    @objc func captureFullPage(_ sender: Any?) {
        if let page = model.frontPage { model.captureFullPage(of: page) }
    }
    @objc func capturePrettyScreenshot(_ sender: Any?) {
        if let page = model.frontPage { model.portraitCapture.capture(page: page, in: model, quick: false) }
    }

    @objc func savePageAs(_ sender: Any?) { model.frontPage?.savePage() }
    @objc func cast(_ sender: Any?) { model.frontPage?.cast() }
    @objc func printPage(_ sender: Any?) { model.frontPage?.print() }
    @objc func viewSource(_ sender: Any?) { model.viewSource() }
    @objc func toggleDevTools(_ sender: Any?) {
        model.frontPage.map { $0.devTools.setOpen($0.devTools.display == nil) }
    }
    @objc func toggleDeveloperMode(_ sender: Any?) { model.developerMode.toggle(for: model.developerModeURL) }
    @objc func inspectElements(_ sender: Any?) { model.frontPage?.devTools.inspect() }
    @objc func javaScriptConsole(_ sender: Any?) { model.frontPage?.devTools.toggleConsole() }
    @objc func networkInspector(_ sender: Any?) { model.frontPage?.devTools.toggleNetwork() }
    @objc func exit(_ sender: Any?) { model.closePeek() }

    private var canExit: Bool {
        model.peek != nil && model.commandBar == nil && model.dialog == nil && model.extensionRequest == nil
            && model.frontPage?.fullscreenOrigin == nil && !(window?.firstResponder is NSText)
            && window?.attachedSheet == nil && model.peek?.isTextFieldActive != true
    }

    @objc func expandPeek(_ sender: Any?) {
        if model.isLittle { model.openInLittleDestination() } else { model.expandPeek() }
    }
    @objc func showLittleMoveMenu(_ sender: Any?) { model.little?.showsMoveMenu = true }
    @objc func openLocation(_ sender: Any?) { model.openCommandBar(.currentTab) }
    @objc func newTab(_ sender: Any?) { model.openCommandBar(.newTab) }
    @objc func addSplitView(_ sender: Any?) { model.addSplitViewPane() }
    @objc func closeFocusedSplitViewPanel(_ sender: Any?) { model.selectedTabID.map { model.close($0) } }
    @objc func separateTabFromSplitView(_ sender: Any?) { model.selectedTabID.map(model.separateFromSplitView) }
    @objc func maximizeCurrentSplitViewPane(_ sender: Any?) { model.expandFocusedSplitViewPane() }
    @objc func switchToSplitViewPane(_ sender: NSMenuItem) { model.switchToSplitViewPane(at: sender.tag - 1) }
    @objc func switchToNextSplitViewPane(_ sender: Any?) { model.switchToAdjacentSplitViewPane(offset: 1) }
    @objc func switchToPreviousSplitViewPane(_ sender: Any?) { model.switchToAdjacentSplitViewPane(offset: -1) }
    @objc func selectNextTab(_ sender: Any?) { model.selectAdjacentTab(1) }
    @objc func selectPreviousTab(_ sender: Any?) { model.selectAdjacentTab(-1) }
    @objc func cycleToNextRecentTab(_ sender: Any?) { model.highlightAdjacentRecentTab(.next) }
    @objc func cycleToPreviousRecentTab(_ sender: Any?) { model.highlightAdjacentRecentTab(.previous) }
    @objc func togglePin(_ sender: Any?) { model.togglePin() }
    @objc func focusSidebar(_ sender: Any?) {
        model.revealSelectedRow()
        layout?.revealCurrentTab()
    }
    @objc func revealCurrentTabInSidebar(_ sender: Any?) { model.revealSelectedRow() }
    @objc func rename(_ sender: Any?) {
        model.renameSelectedRow()
        layout?.revealCurrentTab()
    }
    @objc func duplicate(_ sender: Any?) { model.duplicateSelection() }
    @objc func resetTab(_ sender: Any?) { model.resetSelectedTab() }
    @objc func openExtensionsPicker(_ sender: Any?) { model.openExtensionsPicker() }
    @objc func collapseAllFolders(_ sender: Any?) { model.setAllFoldersExpanded(false) }
    @objc func expandAllFolders(_ sender: Any?) { model.setAllFoldersExpanded(true) }
    @objc func toggleFavorite(_ sender: Any?) { model.toggleFavorite() }

    @objc func newFolder(_ sender: Any?) {
        guard let window, model.sidebarContext == .global else { return }
        let items = model.multiSelectedItemIDs
        DialogSheet.present(on: window) { [weak model] dismiss in
            TextInputDialog(
                title: "New Folder…", text: "", placeholder: "What are you organizing?", confirmTitle: "Create",
                isValidWhenEmpty: false
            ) { title in
                dismiss()
                guard let model else { return }
                if items.isEmpty {
                    model.createFolder(in: model.selectedSpaceID, title: title)
                } else {
                    model.createFolder(wrapping: items, title: title, startEditing: false)
                }
            } onCancel: {
                dismiss()
            }
        }
    }

    @objc func newProfile(_ sender: Any?) {
        ProfileDialogUtils.createProfile(checking: [model.selectedSpaceID], in: model)
    }

    @objc func togglePinnedSection(_ sender: Any?) {
        if let space = model.space { model.togglePinnedSection(of: space.id) }
    }

    @objc func newSpace(_ sender: Any?) {
        model.beginSpaceCreation(after: model.selectedSpaceID)
    }

    @objc func renameSpace(_ sender: Any?) {
        if let space = model.space { TextInputDialog.renameSpace(space, in: model) }
    }

    @objc func editTheme(_ sender: Any?) {
        if let space = model.space { model.presentSpaceStyleEditor(for: space.id, from: .sidebar) }
    }

    @objc func changeProfile(_ sender: Any?) {
        if let space = model.space { ProfileDialogUtils.changeProfile(of: space, in: model) }
    }

    @objc func toggleSpaceManager(_ sender: Any?) {
        if model.library == .spaces { model.exitLibrary() } else { model.viewLibrary(.spaces) }
    }

    @objc func nextSpace(_ sender: Any?) { model.selectAdjacentSpace(1) }
    @objc func previousSpace(_ sender: Any?) { model.selectAdjacentSpace(-1) }
    @objc func focusSpace(_ sender: NSMenuItem) { model.selectSpace(at: sender.tag - 1) }

    @objc func toggleArchive(_ sender: Any?) {
        if model.showingArchive { model.exitLibrary() } else { model.viewLibrary(.archive) }
    }
    @objc func viewHistory(_ sender: Any?) { model.viewHistory() }

    @objc func toggleLibrary(_ sender: Any?) {
        if model.library != nil { model.exitLibrary() } else { model.viewLibrary() }
    }

    @objc func toggleDownloads(_ sender: Any?) {
        if model.showingDownloads { model.exitLibrary() } else { model.viewLibrary(.downloads) }
    }
    @objc func viewMedia(_ sender: Any?) { model.viewLibrary(.media) }
    @objc func toggleSidebarMode(_ sender: Any?) {
        if model.library == .spaces { model.exitLibrary() }
        layout?.toggleSidebar()
    }
    @objc func restoreLastClosed(_ sender: Any?) { model.restoreLastClosed() }
    @objc func clearTabs(_ sender: Any?) { model.clearTabs() }
    @objc func resetVisiblePinnedTabs(_ sender: Any?) { model.resetPinnedTabs() }

    @objc func openTaskManager(_ sender: Any?) { engine.showTaskManager() }
    @objc func revealData(_ sender: Any?) { NSWorkspace.shared.activateFileViewerSelecting([AppEngine.dataDirectory]) }
    @objc func copyInfo(_ sender: Any?) { model.copyInfo(profileCount: engine.allProfiles().count) }

    @objc func share(_ sender: Any?) {
        guard let url = model.frontPage?.url, let view = window?.contentView else { return }
        let top = view.isFlipped ? view.bounds.minY : view.bounds.maxY - 1
        NSSharingServicePicker(items: [url]).show(
            relativeTo: NSRect(x: view.bounds.midX, y: top, width: 1, height: 1), of: view, preferredEdge: .minY)
    }

    @objc func toggleStayOnTop(_ sender: Any?) {
        window.map { $0.level = $0.level == .floating ? .normal : .floating }
    }
    @objc func copyCurrentURL(_ sender: Any?) { model.copyCurrentURLs() }
    @objc func copyCurrentURLAsMarkdown(_ sender: Any?) { model.copyCurrentURLs(asMarkdown: true) }
    @objc func copyCurrentURLAsQuote(_ sender: Any?) { model.copyCurrentURLAsQuote() }

    @objc(arc_performFindPanelAction:) func arcPerformFindPanelAction(_ sender: Any?) {
        switch (sender as? NSMenuItem).flatMap({ NSTextFinder.Action(rawValue: $0.tag) }) {
        case .showFindInterface?: model.beginFindInPage()
        case .nextMatch?: model.findNext(forward: true)
        case .previousMatch?: model.findNext(forward: false)
        case .setSearchString?: model.useSelectionForFind()
        default: break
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

    @objc func addExtension(_ sender: Any?) { model.addExtension() }
    @objc func manageExtensions(_ sender: Any?) { model.manageExtensions() }

    @objc func runExtension(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { model.runExtension(id) }
    }

    @objc func clearArchive(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "Clear the Archive?"
        alert.informativeText = "Every archived tab is removed. This can't be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { model.clearArchive() }
    }

    @objc func closeTab(_ sender: Any?) {
        let rows = model.multiSelectedTabIDs
        if model.peek != nil {
            model.closePeek()
        } else if !rows.isEmpty {
            let splitID = model.selectedTabID.flatMap {
                rows.contains($0) || model.state.isFavorite($0) ? nil : model.state.splitViewID(containing: $0)
            }
            let pinned = model.selectedTabID.map(model.state.isPinned) ?? false
            if let splitID { pinned ? model.closeSplitViewPages(splitID) : model.closeSplitView(splitID) }
            model.archiveTabs(rows)
        } else if let tabID = model.selectedTabID {
            if model.state.splitViewID(containing: tabID) != nil, model.state.isFavorite(tabID) {
                model.deselectSplitView()
            } else if model.state.isPinned(tabID), let splitID = model.state.splitViewID(containing: tabID) {
                model.closeSplitViewPages(splitID)
            } else {
                model.close(tabID)
            }
        } else {
            window?.performClose(sender)
        }
    }

    @objc func selectTab(_ sender: NSMenuItem) {
        if let index = tabIndex(for: sender) { model.selectTab(at: index) }
    }

    private func tabIndex(for item: NSMenuItem) -> Int? {
        let count = model.selectableTabs.count
        let index = item.tag == MainMenu.lastTabTag ? count - 1 : item.tag - 1
        return index >= 0 && index < count ? index : nil
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if item.action == #selector(showLittleMoveMenu(_:)) { return model.littleDestinationSpace != nil }
        if item.action == #selector(toggleStayOnTop(_:)) {
            item.state = window?.level == .floating ? .on : .off
            return true
        }
        if item.action == #selector(expandPeek(_:)), model.isLittle {
            item.title = "Open in \(model.littleDestinationSpace?.name ?? "")"
            item.isHidden = false
            return model.littleDestinationSpace != nil && model.frontPage != nil
        }
        if item.action == #selector(openTaskManager(_:)), !engine.supportsTaskManager { return false }
        if item.action == #selector(exit(_:)) { return canExit }
        if item.action == #selector(expandPeek(_:)) {
            item.title = model.peek != nil ? "Open in \(model.space?.name ?? "")" : "Expand Peek"
            item.isHidden = model.peek == nil
            return model.peek != nil
        }
        if item.action == #selector(closeTab(_:)) {
            item.isHidden = model.libraryModel.isPreviewing
            if item.isHidden { return false }
        }
        if item.action == #selector(clearCacheAndRefresh(_:)) || item.action == #selector(clearCookiesAndRefresh(_:)) {
            item.isHidden = model.frontPage == nil
            if item.isHidden { return false }
        }
        if model.dialog != nil || model.extensionRequest != nil { return false }
        let arrows = ["goBack_Alternate", "goForward_Alternate"]
        if let id = (item as? KeyBindableMenuItem)?.arcKeyBindingID, arrows.contains(id),
            window?.firstResponder is NSText
        {
            return false
        }
        let editsSpace = [
            #selector(newSpace(_:)), #selector(renameSpace(_:)), #selector(editTheme(_:)), #selector(changeProfile(_:)),
            #selector(newFolder(_:)),
        ]
        if model.spaceCreation != nil, let action = item.action, editsSpace.contains(action) { return false }
        if model.sidebarContext != .global, let action = item.action {
            let hidden = [#selector(changeProfile(_:)), #selector(newProfile(_:))]
            if hidden.contains(action) {
                item.isHidden = true
                return false
            }
            let spaces = [
                #selector(newSpace(_:)), #selector(renameSpace(_:)), #selector(editTheme(_:)),
                #selector(toggleSpaceManager(_:)), #selector(nextSpace(_:)), #selector(previousSpace(_:)),
                #selector(focusSpace(_:)), #selector(togglePin(_:)), #selector(toggleFavorite(_:)),
                #selector(togglePinnedSection(_:)), #selector(newFolder(_:)), #selector(resetVisiblePinnedTabs(_:)),
            ]
            if spaces.contains(action) { return false }
            let little = [
                #selector(selectNextTab(_:)), #selector(selectPreviousTab(_:)), #selector(focusSidebar(_:)),
                #selector(clearTabs(_:)), #selector(toggleSidebarMode(_:)), #selector(toggleArchive(_:)),
                #selector(restoreLastClosed(_:)), #selector(toggleLibrary(_:)), #selector(toggleDownloads(_:)),
                #selector(selectTab(_:)), #selector(revealCurrentTabInSidebar(_:)), #selector(viewMedia(_:)),
                #selector(rename(_:)), #selector(duplicate(_:)), #selector(openExtensionsPicker(_:)),
            ]
            if model.isLittle, little.contains(action) { return false }
            let incognito = [
                #selector(addExtension(_:)), #selector(manageExtensions(_:)), #selector(toggleLibrary(_:)),
                #selector(toggleDownloads(_:)), #selector(toggleArchive(_:)), #selector(clearArchive(_:)),
                #selector(clearTabs(_:)), #selector(viewMedia(_:)),
            ]
            if model.sidebarContext == .incognito, incognito.contains(action) {
                let titles = [
                    #selector(toggleLibrary(_:)): "Open Library…", #selector(toggleDownloads(_:)): "View Downloads…",
                    #selector(toggleArchive(_:)): "View Archive…",
                ]
                if let title = titles[action] { item.title = title }
                return false
            }
        } else if item.action == #selector(changeProfile(_:)) || item.action == #selector(newProfile(_:)) {
            item.isHidden = false
        }
        if item.action == #selector(runExtension(_:)) {
            return model.extensionActions.contains { $0.id == item.representedObject as? String }
        }
        if item.action == #selector(togglePin(_:)) {
            guard let tabID = model.selectedTabID, !model.state.isFavorite(tabID) else { return false }
            item.title = model.state.isPinned(tabID) ? "Unpin Tab" : "Pin Tab"
            return true
        }
        if item.action == #selector(toggleDeveloperMode(_:)) {
            let url = model.developerModeURL
            item.isHidden = url == nil
            item.title =
                model.developerMode.isEnabled(for: url)
                ? "Turn off Developer Mode for this site" : "Turn on Developer Mode for this site"
            return url != nil
        }
        if item.action == #selector(toggleFavorite(_:)) {
            guard let tabID = model.selectedTabID else { return false }
            item.title = model.state.isFavorite(tabID) ? "Unfavorite Tab" : "Favorite Tab"
            return true
        }
        if item.action == #selector(togglePinnedSection(_:)) {
            let collapsed = model.space.map { model.collapsedPinnedSpaces.contains($0.id) } ?? false
            item.title = collapsed ? "Expand Pinned Tabs" : "Collapse Pinned Tabs"
            return model.space != nil && model.spaceCreation == nil
        }
        if item.action == #selector(toggleSidebarMode(_:)) {
            item.title = model.sidebarMode == .anchored ? "Hide Sidebar" : "Show Sidebar"
            return true
        }
        if item.action == #selector(focusSpace(_:)) {
            let spaces = model.state.spaces
            item.state =
                spaces.indices.contains(item.tag - 1) && spaces[item.tag - 1].id == model.selectedSpaceID ? .on : .off
            return true
        }
        if item.action == #selector(toggleLibrary(_:)) {
            item.title = model.library != nil ? "Close Library" : "Open Library…"
            return true
        }
        if item.action == #selector(toggleDownloads(_:)) {
            item.title = model.showingDownloads ? "Hide Downloads" : "View Downloads…"
            return true
        }
        if item.action == #selector(toggleArchive(_:)) {
            item.title = model.showingArchive ? "Hide Archive" : "View Archive…"
            return true
        }
        if item.action == #selector(closeTab(_:)) {
            let archives = model.selectedTabID.map { !model.state.keepsAddress($0) } ?? false
            item.title =
                model.peek != nil
                ? "Close Peek"
                : !model.multiSelectedTabIDs.isEmpty ? "Archive Tabs" : archives ? "Archive Tab" : "Close Tab"
            return true
        }
        if item.action == #selector(arcPerformFindPanelAction(_:)) {
            guard model.frontPage != nil else { return false }
            return switch NSTextFinder.Action(rawValue: item.tag) {
            case .showFindInterface?: true
            case .nextMatch?, .previousMatch?: model.isFindInPageVisible && !firstResponderEditsText
            case .setSearchString?: model.canUseSelectionForFind
            default: false
            }
        }
        return switch item.action {
        case #selector(goBack(_:)): model.canGoBack(model.frontPage)
        case #selector(goForward(_:)): model.frontPage?.canGoForward ?? false
        case #selector(stopLoading(_:)): model.frontPage?.isLoading ?? false
        case #selector(resetZoom(_:)): model.canZoom(.reset)
        case #selector(zoomIn(_:)): model.canZoom(.in)
        case #selector(zoomOut(_:)): model.canZoom(.out)
        case #selector(capturePage(_:)), #selector(captureFullPage(_:)), #selector(capturePrettyScreenshot(_:)),
            #selector(savePageAs(_:)), #selector(printPage(_:)):
            model.frontPage != nil
        case #selector(share(_:)): WindowModel.canShare(model.frontPage?.url)
        case #selector(viewSource(_:)): model.frontPage?.url != nil
        case #selector(cast(_:)): model.frontPage?.canCast ?? false
        case #selector(toggleDevTools(_:)), #selector(inspectElements(_:)), #selector(javaScriptConsole(_:)),
            #selector(networkInspector(_:)):
            model.frontPage != nil
        case #selector(addSplitView(_:)): model.canAddSplitViewPane
        case #selector(closeFocusedSplitViewPanel(_:)), #selector(separateTabFromSplitView(_:)),
            #selector(switchToNextSplitViewPane(_:)), #selector(switchToPreviousSplitViewPane(_:)),
            #selector(maximizeCurrentSplitViewPane(_:)):
            model.presentedTabIDs.count > 1
        case #selector(switchToSplitViewPane(_:)):
            model.presentedTabIDs.count > 1 && item.tag <= model.presentedTabIDs.count
        case #selector(selectNextTab(_:)), #selector(selectPreviousTab(_:)): !model.selectableTabs.isEmpty
        case #selector(selectTab(_:)): tabIndex(for: item) != nil
        case #selector(revealCurrentTabInSidebar(_:)): model.selectedTabID != nil && model.peek == nil
        case #selector(toggleSpaceManager(_:)): model.spaces.count > 1
        case #selector(rename(_:)): model.selectedTabID.map { !model.state.isFavorite($0) } ?? false
        case #selector(duplicate(_:)):
            model.selectedTabID != nil && model.multiSelectedItemIDs.count == model.multiSelectedTabIDs.count
        case #selector(resetTab(_:)): model.canResetSelectedTab
        case #selector(openExtensionsPicker(_:)): model.canShowSiteControls
        case #selector(restoreLastClosed(_:)): model.canRestoreLastClosed
        case #selector(clearTabs(_:)): model.canClearTabs
        case #selector(resetVisiblePinnedTabs(_:)): model.canResetPinnedTabs
        case #selector(copyCurrentURL(_:)), #selector(copyCurrentURLAsMarkdown(_:)): model.address != nil
        case #selector(copyCurrentURLAsQuote(_:)):
            model.address != nil && model.frontPage?.selectedText.isEmpty == false
        case #selector(clearArchive(_:)): !model.state.archive.isEmpty
        default: true
        }
    }
}
