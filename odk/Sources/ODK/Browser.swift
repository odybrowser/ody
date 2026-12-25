import AppKit
import Observation

/// One app window in one profile, as ADK's `Browser`. Observable: the engine's events change the actions and the
/// popup.
@MainActor
public protocol Browser: AnyObject, Observable {
    /// The extensions' toolbar actions for the window's selected page, by name, as ADK's toolbar action details.
    var extensionActions: [ExtensionAction] { get }
    /// The popup an action opened, until it closes. One shows at a time.
    var extensionPopup: ExtensionPopup? { get }
    var events: AsyncStream<BrowserEvent> { get }
    /// As a click on its toolbar button: its popup, its click event or its side panel.
    func runExtensionAction(_ id: ExtensionAction.ID)
    func setExtensionPinned(_ pinned: Bool, id: ExtensionAction.ID)
    /// The engine's menu for the action, at the mouse.
    func showExtensionMenu(for id: ExtensionAction.ID)
    func closeExtensionPopup()
}

public enum BrowserEvent {
    /// The engine put a page in the window itself, as an extension's `chrome.tabs.create` does. The app installs it
    /// under a tab, or drops it.
    case opened(any Page, isActive: Bool)
    /// As ADK's `onReceivedRestoredWebContents`: once, when the session restore the browser waited for is over, the
    /// pages the engine restored into the window in this profile. None is a batch too. The app binds each to its tab,
    /// or drops it.
    case restoredPages([RestoredPage])
}

/// As ADK's `BrowserExtensionToolbarActionDetails` with its toolbar position.
public struct ExtensionAction: Identifiable, Equatable {
    public let id: String
    public var name: String
    public var tooltip: String
    /// With the badge drawn in.
    public var icon: NSImage?
    public var isEnabled: Bool
    /// Among the profile's pinned extensions; nil when it isn't pinned.
    public var pinnedPosition: Int?

    public init(
        id: String, name: String, tooltip: String = "", icon: NSImage? = nil, isEnabled: Bool = true,
        pinnedPosition: Int? = nil
    ) {
        self.id = id
        self.name = name
        self.tooltip = tooltip
        self.icon = icon
        self.isEnabled = isEnabled
        self.pinnedPosition = pinnedPosition
    }
}

/// An action's popup page, as ADK's `BrowserExtensionPopup`. Observable: the page sizes itself.
@MainActor
@Observable
public final class ExtensionPopup {
    public let extensionID: String
    /// The engine's until the popup closes; attach it while the popup is shown.
    public let view: NSView
    public var size: CGSize
    @ObservationIgnored private let focusView: () -> Void

    public init(extensionID: String, view: NSView, size: CGSize, focus: @escaping () -> Void = {}) {
        self.extensionID = extensionID
        self.view = view
        self.size = size
        focusView = focus
    }

    /// Gives the page the keyboard once its view is in a window.
    public func focus() { focusView() }
}
