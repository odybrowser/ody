import OdyIdentity

package struct HostClaim: Hashable, Sendable, Codable {
    package let ticket: UInt64
    package let page: PageID
    package let window: WindowID?
    package let pane: PaneID?
    package let generation: UInt64
    package let covers: Bool

    package func outranks(_ other: HostClaim) -> Bool {
        guard let window, window == other.window else { return false }
        if covers != other.covers { return covers }
        return generation > other.generation
    }
}

package enum HostRelease: String, Sendable, Codable {
    case released
    case restored
    case stale
}

package struct PageHostRequest: Hashable, Sendable {
    package let page: PageID
    package let window: WindowID?
    package let pane: PaneID?
    package let generation: UInt64
    package let covers: Bool

    package init(
        page: PageID, window: WindowID? = nil, pane: PaneID? = nil, generation: UInt64 = 0, covers: Bool = false
    ) {
        self.page = page
        self.window = window
        self.pane = pane
        self.generation = generation
        self.covers = covers
    }
}
