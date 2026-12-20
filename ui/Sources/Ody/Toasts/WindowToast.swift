import Foundation

/// Arc's `ToastType`, with the kinds Ody shows.
enum ToastType: Equatable {
    /// A shortcut the page consumed: its binding's ID, the shortcut, and its menu item's title at that moment.
    case webContentConsumedHotkey(String?, shortcut: ARCKeyboardShortcut, title: String)
    case copyTabURL(trackingRemoved: Bool, urls: [URL])
    /// What was done, for the toast that says ⌘Z takes it back.
    case undo(String)
    /// The restored tab and the name of the Space it went back to.
    case tabUnarchived(UUID, location: String)
    /// Arc's `MoveItemsToastType.navigateToMovedTab`: the first tab moved to a Space the window doesn't show.
    case itemsMoved(UUID)
    case zoomChanged(String)
    case capture(String)
    /// The new tab, and the name of its Space when the window doesn't show it.
    case backgroundTabCreated(UUID, space: String?)
    /// The end of a Safari import, as seen in Arc.
    case importSucceeded
    case copiedInfo
    /// As seen in Arc: an ⌥-click in a split that has its four panes.
    case splitViewFull
    case copiedQuote
    /// A full page capture, with the file its Save moves.
    case screenshotCopied(URL)

    /// Arc's five seconds, and the import's as timed there.
    var visibilityDuration: Double { self == .importSucceeded ? 2.5 : ToastConstants.toastVisibilityDuration }
}

/// Arc's `WindowToast`: on a page, or on the window.
struct WindowToast: Identifiable, Equatable {
    enum Location: Equatable {
        case windowContent(UUID)
        case window
        /// Ody's own: the window's content card, whatever page it shows, as Arc's toast window stays over the frame.
        case contentCard
    }

    let id = UUID()
    let type: ToastType
    let location: Location
}

enum ToastConstants {
    static let toastVisibilityDuration = 5.0
}
