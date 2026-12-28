package enum BrowsingMode: String, Hashable, Sendable, Codable {
    case regular
    case incognito
}

package struct ContextID: Hashable, Sendable, Codable {
    package let profile: ProfileID
    package let mode: BrowsingMode

    package init(profile: ProfileID, mode: BrowsingMode) {
        self.profile = profile
        self.mode = mode
    }

    package var isPrivate: Bool { mode == .incognito }
}
