import ODK
import OdyDialogs
import OdyIdentity

@MainActor
final class PageRequestCenter {
    let dialogs = PageRequests<PageDialog>()
    let permissions = PageRequests<PagePermissionRequest>()
    let extensions = PageRequests<PageExtensionRequest>()
    private var awaitedReloads: [PageID: ReloadPrompt] = [:]
    private var reloadPrompts: [ObjectIdentifier: ReloadPrompt] = [:]

    func reload(_ page: any Page, asking prompt: ReloadPrompt) {
        let id = PageID(page.id)
        awaitedReloads[id] = prompt
        page.reload()
        PageLoadEnd.follow(page) { [weak self] in self?.awaitedReloads[id] = nil }
    }

    func ask(_ dialog: PageDialog, on page: PageID) {
        if case .beforeUnload(isReload: true) = dialog.kind, let prompt = awaitedReloads.removeValue(forKey: page) {
            reloadPrompts[ObjectIdentifier(dialog)] = prompt
        }
        dialogs.ask(dialog, on: page)
    }

    func reloadPrompt(of dialog: PageDialog) -> ReloadPrompt? { reloadPrompts[ObjectIdentifier(dialog)] }

    func dismissed(_ dialog: PageDialog) {
        dialogs.take(dialog)
        reloadPrompts[ObjectIdentifier(dialog)] = nil
    }

    func answer(_ dialog: PageDialog, accepting: Bool, text: String = "", suppress: Bool = false) {
        guard dialogs.take(dialog) else { return }
        let prompt = reloadPrompts.removeValue(forKey: ObjectIdentifier(dialog))
        if accepting {
            dialog.accept(text: text, suppress: suppress)
        } else {
            prompt?.cancelled()
            dialog.cancel(suppress: suppress)
        }
    }

    func answer(_ request: PageExtensionRequest, accepting: Bool) {
        guard extensions.take(request) else { return }
        request.respond(accepting)
    }

    func pageEnded(_ page: PageID) {
        dialogs.end(page).forEach { reloadPrompts[ObjectIdentifier($0)] = nil }
        awaitedReloads[page] = nil
        permissions.end(page)
        extensions.end(page)
    }
}
