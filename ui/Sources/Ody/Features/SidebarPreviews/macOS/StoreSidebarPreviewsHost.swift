import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StoreSidebarPreviewsHost: SidebarPreviewsHost {
    weak var scope: WindowScope?

    var shownProfile: UUID? { scope?.shownProfile?.rawValue }
    var selectedTab: UUID? { scope?.selection.current?.rawValue }

    var selectedSpace: UUID? {
        guard let scope, scope.isOpen else { return nil }
        return scope.selection.shownSpace.rawValue
    }

    func previewableAddress(of tab: UUID) -> URL? {
        let content = ContentID(tab)
        guard let scope, scope.kind == .regular, scope.records.keepsAddress(content),
            scope.records.isSelectable(content, in: scope.selection.shownSpace)
        else { return nil }
        return scope.records.content(content)?.address
    }

    func isFavorite(_ tab: UUID) -> Bool { scope?.records.isFavorite(ContentID(tab)) ?? false }

    func open(_ url: URL, in tab: UUID) { scope?.opening.openSaved(url, in: ContentID(tab)) }

    func openInNewTab(_ url: URL) { scope?.opening.newTab(url) }

    func show(_ tab: UUID) { scope?.switching.reveal(ContentID(tab)) }

    func openSignInTab(holding url: URL, from opener: UUID) -> UUID {
        guard let scope else { return opener }
        let tab = scope.opening.make(
            url: URL(string: "https://login.microsoftonline.com/")!, title: "Microsoft sign-in",
            opener: ContentID(opener))
        guard let content = scope.opening.insert(tab, atTopOf: scope.selection.shownSpace) else { return opener }
        scope.features.navigation.waiting.hold(url, for: content, until: .creation)
        scope.switching.select(content)
        return content.rawValue
    }

    func closeCalendarSignIn(_ tab: UUID, returningTo previous: UUID?) {
        let content = ContentID(tab)
        guard let scope, let space = scope.records.space(of: content),
            let store = scope.records.store(holding: content), let owner = store.owner(of: content)
        else { return }
        let restore = scope.selection.chosen[space] == content
        guard (try? store.commit(.removeItems([.tab(owner)]))) != nil else { return }
        guard restore else { return }
        let next = previous.map { ContentID($0) }.flatMap { scope.records.isSelectable($0, in: space) ? $0 : nil }
        scope.switching.show(next, after: nil, in: space)
    }

    func closeOutlookSignIn(_ tab: UUID) { closeCalendarSignIn(tab, returningTo: nil) }

    func context(for profile: UUID) -> any BrowserContext {
        guard let scope else { preconditionFailure("previews asked for a context after their window closed") }
        return scope.app.engine.browserContext(id: profile)
    }

    func explain(_ title: String, _ text: String) {
        guard let window = scope?.window else { return }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.beginSheetModal(for: window, completionHandler: nil)
    }
}
