import Foundation
import ODK
import OdyApplication
import OdyIdentity
import OdyLinkRouting

@MainActor
enum PageRouting {
    static func install(on app: ApplicationScope) {
        let runtime = app.runtime
        let media = app.features.media
        let hosts = app.pageHosts
        let locks = app.locks
        let windows = app.windows
        let requests = app.features.requests
        let scope: (UUID) -> WindowScope? = { [weak runtime] page in
            runtime?.index.pages[PageID(page)].flatMap { windows.scope($0.window) }
        }
        runtime.engine.pageBegan = { page in
            let id = page.id
            DevToolsWindowController.follow(page)
            PageReadinessFollower.follow(page, in: hosts.readiness)
            page.canNavigateExternally = { direction in
                direction == .back
                    && scope(id)?.features.navigation.host?.canReturnToOpener(from: PageID(id)) == true
            }
            page.navigationPolicy = { url, disposition, consumedUserActivation in
                scope(id)?.policy.decide(
                    for: id, to: url, disposition: disposition, consumedUserActivation: consumedUserActivation)
                    ?? .navigate
            }
        }
        runtime.engine.pageEnded = { id in
            DevToolsWindowController.pageClosed(id)
            hosts.readiness.closed(PageID(id))
            hosts.ledger.closed(PageID(id))
            locks.forget(PageID(id))
            media.pageClosed(id)
            requests.pageEnded(PageID(id))
        }
        runtime.engine.asksToLeave = { page in
            scope(page)?.features.requests.dialogs.pending(on: PageID(page)).contains {
                if case .beforeUnload = $0.kind { true } else { false }
            } == true
        }
        runtime.engine.intercept = { event, page in
            switch event {
            case .pictureInPicture(let event): media.handle(event, for: page.id)
            case .webDialogClosed(let dialog): windows.all.forEach { $0.dialogs.closed(dialog) }
            default: return false
            }
            return true
        }
    }
}
