import OdyDomain

package enum PaneAvailability: Hashable, Sendable, Codable {
    case live(PageID)
    case loading(PageID)
    case crashed(PageID)
    case creating
    case held(by: WindowID)
    case unloaded
    case failed

    package var page: PageID? {
        switch self {
        case .live(let page), .loading(let page), .crashed(let page): page
        case .creating, .held, .unloaded, .failed: nil
        }
    }

    package var holder: WindowID? {
        if case .held(let window) = self { window } else { nil }
    }

    package var hostsPage: Bool {
        switch self {
        case .live, .loading: true
        case .crashed, .creating, .held, .unloaded, .failed: false
        }
    }
}
