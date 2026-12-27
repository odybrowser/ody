import AppKit
import ODK
import Observation

@MainActor
@Observable
final class ContentSnapshotClient {
    private struct Entry {
        weak var page: (any Page)?
        var image: NSImage
    }

    private static let maxCount = 20

    private var entries: [UUID: Entry] = [:]
    @ObservationIgnored private var leastRecentlyUsed: [UUID] = []

    func snapshot(of page: any Page) -> NSImage? {
        guard let image = entries[page.id]?.image else { return nil }
        use(page.id)
        return image
    }

    func storeSnapshot(_ image: NSImage, of page: any Page) {
        entries = entries.filter { $0.value.page != nil }
        entries[page.id] = Entry(page: page, image: image)
        use(page.id)
        leastRecentlyUsed.removeAll { entries[$0] == nil }
        while leastRecentlyUsed.count > Self.maxCount { entries[leastRecentlyUsed.removeFirst()] = nil }
    }

    private func use(_ id: UUID) {
        leastRecentlyUsed.removeAll { $0 == id }
        leastRecentlyUsed.append(id)
    }
}
