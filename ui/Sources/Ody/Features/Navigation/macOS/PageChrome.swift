import AppKit
import ODK
import OdyDomain
import OdyIdentity

@MainActor
protocol PageChrome: AnyObject {
    var frontPage: (any Page)? { get }
    var selectedPage: (any Page)? { get }
    var hasPeek: Bool { get }
    var address: URL? { get }
    var theme: WindowTheme { get }
    var window: NSWindow? { get }
    var barColors: TopBarColorClient { get }
    var keyBindings: KeyBindingsClient { get }

    func page(of content: ContentID) -> (any Page)?
    func addressLabel(of content: ContentID, whole: Bool) -> String?
    func select(_ content: ContentID)
    func copyAddress(of content: ContentID)
    func copyAddress(of page: any Page)
    func trackPeekBar(over page: (any Page)?)
}

extension PageChrome {
    func shortcut(for command: String) -> ARCKeyboardShortcut? { keyBindings.state.shortcut(for: command) }
}
