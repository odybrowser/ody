import Foundation

package enum CaptureNotice: Sendable, Equatable {
    case failed, inProgress, copied, copyFailed, messagesUnavailable, savedToLibrary, removedFromLibrary
    case fullPageCopied(URL)
    case fullPageCopyFailed(URL)
    case saveFailed(URL, reason: String)

    package var text: String? {
        switch self {
        case .failed: "Couldn’t capture this page"
        case .inProgress: "Capture in Progress…"
        case .copied: "Copied Image"
        case .copyFailed: "Couldn’t copy capture"
        case .messagesUnavailable: "Messages is unavailable"
        case .savedToLibrary: "Saved to Library"
        case .removedFromLibrary: "Removed from Library"
        case .fullPageCopied, .fullPageCopyFailed, .saveFailed: nil
        }
    }
}
