import Foundation

package enum ToastMessage: Equatable, Sendable {
    case webContentConsumedHotkey(String?, keys: String, title: String)
    case copyTabURL(trackingRemoved: Bool, count: Int)
    case undo(String)
    case tabUnarchived(UUID, location: String)
    case itemsMoved(UUID)
    case movePending(count: Int)
    case zoomChanged(String)
    case capture(String)
    case backgroundTabCreated(UUID, space: String?)
    case importSucceeded
    case copiedInfo
    case splitViewFull
    case copiedQuote
    case screenshotCopied(URL)
    case screenshotCopyFailed(URL)
    case screenshotSaveFailed(URL, reason: String)
    case popupBlocked(count: Int)

    package var visibilityDuration: Double {
        switch self {
        case .importSucceeded: 2.5
        case .movePending: 86_400
        case .screenshotSaveFailed: 10
        default: 5
        }
    }

    package var staysWhileHovered: Bool {
        if case .backgroundTabCreated = self { true } else { false }
    }

    package var text: String? {
        switch self {
        case .copyTabURL(let trackingRemoved, let count):
            switch (trackingRemoved, count > 1) {
            case (false, false): "Copied Current URL"
            case (false, true): "Copied URLs"
            case (true, false): "Copied a clean link without trackers"
            case (true, true): "Copied clean links without trackers"
            }
        case .tabUnarchived(_, let location): "Tab restored to \(location). Click to view."
        case .itemsMoved: "Tab moved! Click to go there."
        case .movePending(let count): count == 1 ? "Still moving the tab…" : "Still moving \(count) tabs…"
        case .zoomChanged(let text), .capture(let text): text
        case .splitViewFull: "Cannot Add New Pane"
        case .backgroundTabCreated(_, let space): space.map { "New Tab Created in \($0)" } ?? "New Tab Created"
        case .importSucceeded: "Success! We imported all of your stuff"
        case .popupBlocked(let count): count == 1 ? "Pop-up blocked" : "\(count) pop-ups blocked"
        case .webContentConsumedHotkey, .undo, .copiedInfo, .copiedQuote, .screenshotCopied, .screenshotCopyFailed,
            .screenshotSaveFailed:
            nil
        }
    }
}

package struct Toast: Identifiable, Equatable, Sendable {
    package enum Location: Equatable, Sendable {
        case windowContent(UUID)
        case window
        case contentCard
    }

    package let id = UUID()
    package let message: ToastMessage
    package let location: Location

    package init(message: ToastMessage, location: Location) {
        self.message = message
        self.location = location
    }
}
