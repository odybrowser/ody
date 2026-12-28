import AppKit
import ODK
import OdyApplication
import OdyDomain
import OdyIdentity

@MainActor
final class StorePageChrome: PageChrome {
    weak var scope: WindowScope?
    let barColors: TopBarColorClient
    let keyBindings: KeyBindingsClient

    init(barColors: TopBarColorClient, keyBindings: KeyBindingsClient) {
        self.barColors = barColors
        self.keyBindings = keyBindings
    }

    var frontPage: (any Page)? { scope?.front.page }
    var selectedPage: (any Page)? { scope?.pages.shown }
    var hasPeek: Bool { scope?.peeks.front != nil }
    var address: URL? { scope?.front.address }
    var theme: WindowTheme { scope?.theme ?? .default }
    var window: NSWindow? { scope?.window }

    func page(of content: ContentID) -> (any Page)? { scope?.pages.contents[content] }

    func addressLabel(of content: ContentID, whole: Bool) -> String? {
        guard let url = scope?.pages.contents[content]?.url ?? scope?.records.content(content)?.address else {
            return nil
        }
        guard whole, let scheme = url.scheme else { return AddressLabel.text(url) }
        return String(url.absoluteString.dropFirst(scheme.count + 3))
    }

    func select(_ content: ContentID) { scope?.switching.select(content) }

    func copyAddress(of content: ContentID) { scope?.links.copy(content) }

    func copyAddress(of page: any Page) { scope?.links.copy(page) }

    func trackPeekBar(over page: (any Page)?) { scope?.toolbars.track(page, for: .peek) }
}

extension WindowScope {
    func addressLabel(in space: SpaceID) -> String? {
        if space == selection.shownSpace, features.spaces.creation == nil {
            return front.address.map(AddressLabel.text)
        }
        return selection.chosen[space].flatMap { features.chrome.addressLabel(of: $0, whole: false) }
    }

    var sidebarAddress: SidebarAddress {
        SidebarAddress(
            label: addressLabel(in: selection.shownSpace), awaitsPane: presentation.pending != nil,
            inSplit: selection.presented.count > 1,
            hasFavorites: kind == .regular
                && sidebarQueries.favorites(of: selection.shownSpace)?.tiles.isEmpty == false,
            isPrivate: kind == .incognito)
    }
}
