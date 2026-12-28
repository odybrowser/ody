package enum BlockListToggle: Sendable {
    case ads
    case trackers
    case cookieBanners

    var enabling: BlockListCategory {
        switch self {
        case .ads: .generic
        case .trackers: .privacy
        case .cookieBanners: .cookies
        }
    }

    var categories: Set<BlockListCategory> { self == .ads ? [.generic, .regional] : [enabling] }
}
