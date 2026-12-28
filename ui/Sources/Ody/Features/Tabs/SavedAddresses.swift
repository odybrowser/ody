import Foundation
import OdyDomain
import OdyIdentity

@MainActor
package final class SavedAddresses {
    private let records: WindowRecords
    private let selection: WindowSelection
    private let pages: any TabPages

    package init(records: WindowRecords, selection: WindowSelection, pages: any TabPages) {
        self.records = records
        self.selection = selection
        self.pages = pages
    }

    package var canResetSelected: Bool { selection.current.map(hasLeft) ?? false }

    package func resetSelected() {
        guard let content = selection.current, let url = records.content(content)?.address else { return }
        pages.loadLive(url, in: content)
    }

    package var canResetPinned: Bool { !movedPinned.isEmpty }

    package func resetPinned() {
        for content in movedPinned {
            if let url = records.content(content)?.address { pages.loadLive(url, in: content) }
        }
    }

    package func setAddress(of content: ContentID, to url: URL) {
        _ = try? records.store(holding: content)?.commit(.setSavedAddress(content, url, title: ""))
        pages.loadLive(url, in: content)
    }

    private var movedPinned: [ContentID] {
        let space = selection.shownSpace
        guard let store = records.store(owning: space) else { return [] }
        return store.records.tabs(under: .container(.pinned(space)))
            .flatMap { store.tab($0)?.contents.ids.elements ?? [] }.filter(hasLeft)
    }

    private func hasLeft(_ content: ContentID) -> Bool {
        records.leftAddress(of: content, at: pages.liveAddress(of: content)) != nil
    }
}
