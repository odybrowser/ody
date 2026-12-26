import AppKit
import ODK

@MainActor
final class LegacySidebarPreviewsHost: SidebarPreviewsHost {
    weak var model: WindowModel?

    var shownProfile: UUID? { model?.shownProfileID }
    var selectedTab: UUID? { model?.selectedTabID }

    var selectedSpace: UUID? {
        guard let model, model.isOpen else { return nil }
        return model.selectedSpaceID
    }

    func previewableAddress(of tab: UUID) -> URL? {
        guard let model, model.sidebarContext == .global, model.state.keepsAddress(tab),
            model.state.isSelectable(tab, in: model.selectedSpaceID)
        else { return nil }
        return model.state.tree.tab(tab)?.url
    }

    func isFavorite(_ tab: UUID) -> Bool { model?.state.isFavorite(tab) ?? false }
    func open(_ url: URL, in tab: UUID) { model?.openSaved(url, in: tab) }
    func openInNewTab(_ url: URL) { model?.newTab(url) }
    func show(_ tab: UUID) { model?.show(tab) }

    func openSignInTab(holding url: URL, from opener: UUID) -> UUID {
        model?.openSignInTab(holding: url, from: opener) ?? opener
    }

    func closeCalendarSignIn(_ tab: UUID, returningTo previous: UUID?) {
        model?.closeSignInTab(tab, returningTo: previous)
    }

    func closeOutlookSignIn(_ tab: UUID) { model?.closeSignInTab(tab) }

    func context(for profile: UUID) -> any BrowserContext {
        guard let model else { preconditionFailure("previews asked for a context after their window closed") }
        return model.context(for: profile)
    }

    func explain(_ title: String, _ text: String) {
        guard let window = model?.window else { return }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.beginSheetModal(for: window, completionHandler: nil)
    }
}
