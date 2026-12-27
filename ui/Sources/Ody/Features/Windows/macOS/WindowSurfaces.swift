import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdySwitcher

@MainActor
final class WindowSurfaces {
    private weak var controller: BrowserWindowController?
    private let filePreview = WindowPreviewPanel()
    private let extensionPopup = ExtensionPopupWindow()
    private let littleMoveMenu = LittleBrowserMoveMenuWindowController()
    private var switcher: (requestedAt: Date, controller: SwitcherWindowController)?
    private var fullscreenPage: FullscreenPage?
    private var webDialog: WebDialogWindowController?

    private var scope: WindowScope? { controller?.scope }
    private var window: NSWindow? { controller?.window }

    func observe(_ controller: BrowserWindowController) {
        self.controller = controller
        observeTitle()
        observeFilePreview()
        observeLittleMoveMenu()
        observeExtensionPopup()
        observeSwitcher()
        observeWebDialog()
        observeFullscreenPage()
    }

    func end() {
        fullscreenPage?.dismiss(refocus: false)
        fullscreenPage = nil
        switcher?.controller.close()
        filePreview.close()
        littleMoveMenu.close()
        extensionPopup.close()
        webDialog?.end()
    }

    private func follow<Value>(_ value: () -> Value, then again: @escaping @MainActor (WindowSurfaces) -> Void) -> Value
    {
        withObservationTracking(value) { [weak self] in
            Task { @MainActor in if let self { again(self) } }
        }
    }

    private func observeTitle() {
        guard let scope else { return }
        let (title, peeks) = follow({
            let shown = scope.selection.shownSpace
            let title = scope.selection.current.flatMap { scope.sidebarQueries.tab($0, in: shown)?.title } ?? ""
            return (title, scope.peeks.front != nil)
        }) { $0.observeTitle() }
        if let window, scope.kind == .little {
            window.title = title.isEmpty ? "Little Ody" : title
            if !title.isEmpty { NSApp.changeWindowsItem(window, title: "Little Ody — \(title)", filename: false) }
        } else {
            let space = scope.records.space(scope.selection.shownSpace)?.name
            window?.title = peeks ? space ?? "Ody" : title.isEmpty ? "Ody" : title
        }
    }

    private func observeFilePreview() {
        guard let scope else { return }
        let library = scope.libraryModel
        let shown = follow({ library.isPreviewing }) { $0.observeFilePreview() }
        guard let window else { return }
        if shown {
            filePreview.show(over: window, onClose: { library.perform(.closePreview) }) {
                PreviewContent(library: library)
            }
        } else {
            filePreview.close()
        }
    }

    private func observeLittleMoveMenu() {
        guard let scope else { return }
        let features = scope.features
        let shown = follow({ features.little.showsMoveMenu }) { $0.observeLittleMoveMenu() }
        guard let window else { return }
        if shown {
            littleMoveMenu.show(over: window, little: features.little, spaces: features.spaces)
        } else {
            littleMoveMenu.close()
        }
    }

    private func observeExtensionPopup() {
        guard let scope else { return }
        let extensions = scope.features.extensions
        let popup = follow({
            _ = extensions.popup?.size
            return extensions.popup
        }) { $0.observeExtensionPopup() }
        guard let window, let popup else { return extensionPopup.close() }
        extensionPopup.show(popup, over: window) { extensions.closePopup() }
    }

    private func observeSwitcher() {
        guard let scope else { return }
        let features = scope.features
        let requestedAt = follow({ features.switcher.switcher?.requestedAt }) { $0.observeSwitcher() }
        guard switcher?.requestedAt != requestedAt else { return }
        switcher?.controller.close()
        switcher = nil
        guard let window, let requestedAt else { return }
        let controller = SwitcherWindowController(
            controller: features.switcher, cards: features.switcherCards, requestedAt: requestedAt, parent: window)
        switcher = (requestedAt, controller)
        controller.beginObservingEvents()
    }

    private func observeFullscreenPage() {
        guard let scope else { return }
        let features = scope.features
        let (page, origin, presentingControls) = follow({
            let page = scope.front.page
            return (
                page, page?.fullscreenOrigin,
                features.commandBar.bar != nil || features.shownDialog != nil
                    || features.waitingPermissionRequest != nil || features.shownExtensionRequest != nil
            )
        }) { $0.observeFullscreenPage() }
        if let current = fullscreenPage, current.page.id != page?.id || origin == nil || presentingControls {
            fullscreenPage = nil
            current.dismiss(refocus: current.page.id == page?.id && !presentingControls)
            if current.page.id != page?.id { current.page.exitFullscreen() }
        }
        guard controller?.isClosing == false, let page, let origin, let content = window?.contentView else { return }
        if presentingControls { return page.exitFullscreen() }
        if let fullscreenPage {
            fullscreenPage.showHint(for: origin)
        } else {
            fullscreenPage = FullscreenPage(
                page: page, in: content, origin: origin, window: scope.id, ledger: scope.app.pageHosts.ledger,
                focus: features.focus)
            if fullscreenPage == nil { page.exitFullscreen() }
        }
    }

    private func observeWebDialog() {
        guard let scope else { return }
        let dialog = follow({ scope.dialogs.shown }) { $0.observeWebDialog() }
        guard webDialog?.dialog !== dialog else { return }
        webDialog?.end()
        webDialog = nil
        guard let window, let dialog else { return }
        let controller = WebDialogWindowController(dialog: dialog)
        webDialog = controller
        controller.begin(on: window)
    }
}
