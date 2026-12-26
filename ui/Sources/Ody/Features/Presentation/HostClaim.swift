import OdyDomain

package struct HostClaim: Hashable, Sendable, Codable {
    package let ticket: UInt64
    package let page: PageID
    package let window: WindowID?
    package let pane: PaneID?
    package let generation: UInt64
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

    package init(page: PageID, window: WindowID? = nil, pane: PaneID? = nil, generation: UInt64 = 0) {
        self.page = page
        self.window = window
        self.pane = pane
        self.generation = generation
    }
}
