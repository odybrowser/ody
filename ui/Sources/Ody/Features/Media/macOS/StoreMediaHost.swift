import AppKit
import ODK
import OdyApplication
import OdyDomain

@MainActor
final class StoreMediaHost: MediaHost {
    private let windows: OpenWindows

    init(windows: OpenWindows) {
        self.windows = windows
    }

    private func holder(of page: UUID) -> WindowScope? { windows.all.first { $0.pages.page(page) != nil } }

    private func isOnScreen(_ scope: WindowScope) -> Bool { !NSApp.isHidden && scope.window?.isMiniaturized != true }

    func page(_ id: UUID) -> (any Page)? { windows.all.lazy.compactMap { $0.pages.page(id) }.first }

    func presentedPages(in window: NSWindow?) -> [any Page] {
        windows.all.filter { window == nil || $0.window === window }.flatMap { $0.pages.presented }
    }

    func isPresented(_ page: UUID) -> Bool {
        windows.all.contains { scope in isOnScreen(scope) && scope.pages.presented.contains { $0.id == page } }
    }

    func isPrivate(_ page: UUID) -> Bool { holder(of: page)?.kind == .incognito }

    func blocksAutomaticPictureInPicture(_ page: UUID) -> Bool {
        guard let scope = holder(of: page), let content = scope.pages.content(showing: page),
            let url = scope.pages.contents[content]?.url, let context = scope.records.key(of: content)?.context
        else { return false }
        let settings = scope.app.runtime.engine.context(context).changedSiteSettings(for: url)
        return settings?.first { $0.type == .automaticPictureInPicture }?.value == .block
    }

    func toggleMuted(_ page: UUID) { holder(of: page)?.tabs.toggleMuted(page: page) }

    func showTab(of page: UUID) { holder(of: page)?.showPage(page) }
}
