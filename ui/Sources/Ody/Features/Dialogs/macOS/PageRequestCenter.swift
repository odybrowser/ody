import ODK
import OdyApplication
import OdyIdentity

@MainActor
final class PageRequestCenter {
    let dialogs = PageRequests<PageDialog>()
    let permissions = PageRequests<PagePermissionRequest>()
    let extensions = PageRequests<PageExtensionRequest>()

    func answer(_ dialog: PageDialog, accepting: Bool, text: String = "", suppress: Bool = false) {
        guard dialogs.take(dialog) else { return }
        if accepting { dialog.accept(text: text, suppress: suppress) } else { dialog.cancel(suppress: suppress) }
    }

    func answer(_ request: PageExtensionRequest, accepting: Bool) {
        guard extensions.take(request) else { return }
        request.respond(accepting)
    }

    func pageEnded(_ page: PageID) {
        dialogs.end(page)
        permissions.end(page)
        extensions.end(page)
    }
}
