import Foundation
import ODK
import OdyDomain

@MainActor
enum LegacyPageRouting {
    static func install(on runtime: PageRuntime, store: SidebarStore, pictureInPicture: PictureInPicture) {
        let window: (UUID) -> WindowModel? = { [weak runtime] in runtime?.host(of: PageID($0)) as? WindowModel }
        runtime.engine.pageBegan = { page in
            let pageID = page.id
            DevToolsWindowController.follow(page)
            WebContentReadiness.follow(page)
            page.canNavigateExternally = { direction in
                direction == .back && window(pageID)?.canNavigateBack(from: pageID) == true
            }
            page.navigationPolicy = { url, disposition in
                window(pageID)?.decidePolicy(for: pageID, to: url, disposition: disposition) ?? .navigate
            }
        }
        runtime.engine.pageEnded = { [weak store] pageID in
            DevToolsWindowController.pageClosed(pageID)
            WebContentReadiness.pageClosed(pageID)
            store?.urlLocks[pageID] = nil
            pictureInPicture.pageClosed(pageID)
        }
        runtime.engine.intercept = { [weak store] event, page in
            switch event {
            case .pictureInPicture(let event): pictureInPicture.handle(event, for: page.id)
            case .webDialogClosed(let dialog): store?.windows.forEach { $0.webDialogClosed(dialog) }
            default: return false
            }
            return true
        }
    }
}
