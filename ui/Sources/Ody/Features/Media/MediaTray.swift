import OdyIdentity

package struct MediaTray: Sendable {
    package struct Entry: Sendable, Equatable {
        package let page: PageID
        package let type: MediaControlsType
    }

    package static let limit = 5
    package private(set) var entries: [Entry] = []
    private var unpresented: Set<PageID> = []

    package init() {}

    package mutating func presentationChanged(of page: PageID, isPresented: Bool) -> Bool {
        guard isPresented == unpresented.contains(page) else { return false }
        if isPresented { unpresented.remove(page) } else { unpresented.insert(page) }
        return true
    }

    package mutating func set(_ type: MediaControlsType?, for page: PageID) {
        let index = entries.firstIndex { $0.page == page }
        if let type {
            guard index == nil else { return }
            entries.append(Entry(page: page, type: type))
            entries.removeFirst(max(0, entries.count - Self.limit))
        } else if let index {
            entries.remove(at: index)
        }
    }

    package mutating func close(_ page: PageID) {
        entries.removeAll { $0.page == page }
    }

    package mutating func forget(_ page: PageID) {
        close(page)
        unpresented.remove(page)
    }

    package func visible(
        inPrivateWindow: Bool, isPrivate: (PageID) -> Bool, state: (PageID) -> PictureInPictureState?
    ) -> [Entry] {
        entries.filter { isPrivate($0.page) == inPrivateWindow && state($0.page)?.canShowMediaControls ?? true }
    }
}
