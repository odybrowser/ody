import OdyIdentity

package enum PeekAnchorage: Hashable, Sendable {
    case content(ContentID)
    case archived(ArchiveEntryID)
}

package struct PeekFront: Equatable, Sendable {
    package let source: PeekAnchorage
    package let page: PageID

    package init(source: PeekAnchorage, page: PageID) {
        self.source = source
        self.page = page
    }
}
