import AppKit
import ODK
import OdyDomain

@MainActor
final class LegacyPageChrome: PageChrome {
    weak var model: WindowModel?
    let barColors: TopBarColorClient
    let keyBindings: KeyBindingsClient

    init(barColors: TopBarColorClient, keyBindings: KeyBindingsClient) {
        self.barColors = barColors
        self.keyBindings = keyBindings
    }

    var frontPage: (any Page)? { model?.frontPage }
    var selectedPage: (any Page)? { model?.page }
    var hasPeek: Bool { model?.peek != nil }
    var address: URL? { model?.address }
    var theme: WindowTheme { model?.theme ?? .default }
    var window: NSWindow? { model?.window }

    func page(of content: ContentID) -> (any Page)? { model?.pages[content.rawValue] }

    func addressLabel(of content: ContentID, whole: Bool) -> String? {
        model?.addressLabel(of: content.rawValue, whole: whole)
    }

    func select(_ content: ContentID) { model?.select(content.rawValue) }
    func copyAddress(of content: ContentID) { model?.copyURL(of: content.rawValue) }
    func copyAddress(of page: any Page) { model?.copyURL(of: page) }
    func trackPeekBar(over page: (any Page)?) { model?.trackPeekToolbarPage(page) }
}
