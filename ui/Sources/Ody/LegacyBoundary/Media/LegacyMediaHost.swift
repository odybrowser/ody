import AppKit
import ODK

@MainActor
final class LegacyMediaHost: MediaHost {
    private weak var store: SidebarStore?

    init(store: SidebarStore) { self.store = store }

    private func holder(of page: UUID) -> WindowModel? { store?.windows.first { $0.page(id: page) != nil } }

    private func isOnScreen(_ window: WindowModel) -> Bool {
        !NSApp.isHidden && window.window?.isMiniaturized != true
    }

    func page(_ id: UUID) -> (any Page)? { store?.windows.lazy.compactMap { $0.page(id: id) }.first }

    func presentedPages(in window: NSWindow?) -> [any Page] {
        guard let store else { return [] }
        return store.windows.filter { window == nil || $0.window === window }.flatMap(\.presentedPages)
    }

    func isPresented(_ page: UUID) -> Bool {
        store?.windows.contains { window in
            isOnScreen(window) && window.presentedPages.contains { $0.id == page }
        } ?? false
    }

    func isPrivate(_ page: UUID) -> Bool { holder(of: page)?.sidebarContext == .incognito }

    func blocksAutomaticPictureInPicture(_ page: UUID) -> Bool {
        holder(of: page)?.siteSetting(.automaticPictureInPicture, ofPage: page) == .block
    }

    func toggleMuted(_ page: UUID) { holder(of: page)?.toggleMuted(page: page) }
    func showTab(of page: UUID) { holder(of: page)?.showPage(page) }
}
